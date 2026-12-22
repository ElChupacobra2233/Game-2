// Position-based cloth with small steps, long range tethers from the hook,
// dihedral bending with a little plastic set and spheres for self contact.
#include <cmath>
#include <cstdio>
#include <cstring>
#include <vector>
#include <algorithm>
#include <cstdint>
typedef double R;
struct V { R x,y,z; };
static inline V operator+(V a,V b){return {a.x+b.x,a.y+b.y,a.z+b.z};}
static inline V operator-(V a,V b){return {a.x-b.x,a.y-b.y,a.z-b.z};}
static inline V operator*(V a,R s){return {a.x*s,a.y*s,a.z*s};}
static inline R dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
static inline V cross(V a,V b){return {a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
static inline R len(V a){return std::sqrt(dot(a,a));}

struct Params {
	R dt; int32_t substeps; int32_t frames;
	R gravity, drag, damp;
	R thick;          // contact distance between layers
	R friction, wall_friction;
	R yield, creep;   // plastic set of creases
	R wall;           // wall plane x (coat stays at x>=wall)
	R cap_x0, cap_y0, cap_y1; // moulded rail of the panelling: x limit between two heights
	R board_x;        // panelling below cap_y0
	R rail_x, rail_y0; // coat rail: x limit above rail_y0
	R stretch_limit;
	R push_x;         // nothing further out than this
	R wind_x, wind_y, wind_z;
	R visc, contact_soft;
	int32_t regrid, spare_;
	R card_x, card_y0, card_y1, card_z0, card_z1, card_slope; // a stiff card in front of the cloth
};

extern "C" int drape(int nv, R* pos, R* vel, const R* w,
	int ne, const int32_t* edge, const R* rest, const R* comply,
	int nh, const int32_t* hinge, const R* stiff, R* angle,
	int nt, const int32_t* tv, const R* anchor, const R* tl,
	const int32_t* near_start, const int32_t* near_list,   // vertices that never collide with each other
	int ns, const R* solid, const R* solid_r,              // static spheres (hook, neighbouring coat)
	int nf, const int32_t* face,
	const R* thickscale,
	const Params* P)
{
	std::vector<V> x(nv), p(nv), v(nv);
	for(int i=0;i<nv;i++){ x[i]={pos[3*i],pos[3*i+1],pos[3*i+2]}; v[i]={vel[3*i],vel[3*i+1],vel[3*i+2]}; }
	const int S=P->substeps; const R h=P->dt/S, ih2=1./(h*h);
	const R t0=P->thick, search=t0*1.0+.0045;
	std::vector<std::pair<int32_t,int32_t>> pairs; std::vector<std::pair<int32_t,int32_t>> spairs;
	std::vector<int32_t> head, next(nv), key(nv); const int M=1<<17; head.resize(M);
	std::vector<int32_t> shead(M,-1), snext(ns);
	auto hashc=[&](int a,int b,int c){ uint32_t q=(uint32_t)a*73856093u ^ (uint32_t)b*19349663u ^ (uint32_t)c*83492791u; return (int)(q&(M-1)); };
	const R cell=search;
	R smax=0; for(int i=0;i<ns;i++) smax=std::max(smax,solid_r[i]);
	const R scell=std::max(cell,smax+t0*.5+.004);
	for(int i=0;i<ns;i++){ int k=hashc((int)std::floor(solid[3*i]/scell),(int)std::floor(solid[3*i+1]/scell),(int)std::floor(solid[3*i+2]/scell)); snext[i]=shead[k]; shead[k]=i; }
	auto wall_at=[&](R y){
		R lim=P->wall;
		if(y<P->cap_y0) lim=std::max(lim,P->board_x);
		else if(y<P->cap_y1) lim=std::max(lim,P->cap_x0);
		if(y>P->rail_y0) lim=std::max(lim,P->rail_x);
		return lim+t0*.5;
	};
	for(int f=0;f<P->frames;f++){
		for(int s=0;s<S;s++){
			if(s%P->regrid==0){
		// neighbours, several times a frame
		std::fill(head.begin(),head.end(),-1); pairs.clear(); spairs.clear();
		for(int i=0;i<nv;i++){
			int a=(int)std::floor(x[i].x/cell),b=(int)std::floor(x[i].y/cell),c=(int)std::floor(x[i].z/cell);
			for(int da=-1;da<=1;da++)for(int db=-1;db<=1;db++)for(int dc=-1;dc<=1;dc++){
				for(int j=head[hashc(a+da,b+db,c+dc)];j>=0;j=next[j]){
					V d=x[i]-x[j]; if(dot(d,d)>search*search) continue;
					bool skip=false; for(int k=near_start[i];k<near_start[i+1];k++) if(near_list[k]==j){skip=true;break;}
					if(!skip) pairs.push_back({i,j});
				}
			}
			int k=hashc(a,b,c); next[i]=head[k]; head[k]=i;
			if(ns){
				int a2=(int)std::floor(x[i].x/scell),b2=(int)std::floor(x[i].y/scell),c2=(int)std::floor(x[i].z/scell);
				for(int da=-1;da<=1;da++)for(int db=-1;db<=1;db++)for(int dc=-1;dc<=1;dc++)
					for(int j=shead[hashc(a2+da,b2+db,c2+dc)];j>=0;j=snext[j]){
						V d=x[i]-V{solid[3*j],solid[3*j+1],solid[3*j+2]}; R rr=solid_r[j]+t0*.5+.004;
						if(dot(d,d)<rr*rr) spairs.push_back({i,j});
					}
			}
		}
		// duplicates can appear when two cells share a bucket
		std::sort(pairs.begin(),pairs.end()); pairs.erase(std::unique(pairs.begin(),pairs.end()),pairs.end());
		std::sort(spairs.begin(),spairs.end()); spairs.erase(std::unique(spairs.begin(),spairs.end()),spairs.end());
			}
			const R keep=std::max(0.,1.-P->damp*h);
			// air drag against the face of the cloth
			if(P->drag>0){
				static std::vector<V> acc; acc.assign(nv,V{0,0,0});
				for(int k=0;k<nf;k++){ int a=face[3*k],b=face[3*k+1],c=face[3*k+2];
					V n=cross(x[b]-x[a],x[c]-x[a]); R l=len(n); if(l<1e-12) continue; n=n*(1./l);
					V u=(v[a]+v[b]+v[c])*(1./3.)-V{P->wind_x,P->wind_y,P->wind_z};
					V fr=n*(-dot(n,u)*l*.5*P->drag/3.);
					acc[a]=acc[a]+fr; acc[b]=acc[b]+fr; acc[c]=acc[c]+fr; }
				for(int i=0;i<nv;i++){ R k=w[i]*h; if(k*P->drag*1e-4>.5) k=.5; v[i]=v[i]+acc[i]*k; }
			}
			for(int i=0;i<nv;i++){ p[i]=x[i]; if(w[i]>0){ v[i]=v[i]*keep; v[i].y-=P->gravity*h; 
				R sp=len(v[i]); if(sp>P->stretch_limit) v[i]=v[i]*(P->stretch_limit/sp);
				x[i]=x[i]+v[i]*h; } }
			// length, alternating the direction of the sweep
			for(int q=0;q<ne;q++){ int k=q; int a=edge[2*k],b=edge[2*k+1]; R ws=w[a]+w[b]; if(ws==0) continue;
				V d=x[a]-x[b]; R l=len(d); if(l<1e-12) continue;
				R C=l-rest[k]; d=d*(-C/(l*(ws+comply[k]*ih2))); x[a]=x[a]+d*w[a]; x[b]=x[b]-d*w[b]; }
			// bending
			for(int k=0;k<nh;k++){ int i1=hinge[4*k],i2=hinge[4*k+1],i3=hinge[4*k+2],i4=hinge[4*k+3];
				V e=x[i2]-x[i1]; R el=len(e); if(el<1e-9) continue;
				V n1=cross(x[i1]-x[i3],x[i2]-x[i3]), n2=cross(x[i2]-x[i4],x[i1]-x[i4]);
				R a1=dot(n1,n1),a2=dot(n2,n2); if(a1<1e-18||a2<1e-18) continue;
				R th=std::atan2(dot(cross(n1,n2),e)/el,dot(n1,n2));
				V g3=n1*(el/a1), g4=n2*(el/a2);
				V g1=n1*(dot(x[i3]-x[i2],e)/(el*a1))+n2*(dot(x[i4]-x[i2],e)/(el*a2));
				V g2=n1*(-dot(x[i3]-x[i1],e)/(el*a1))+n2*(-dot(x[i4]-x[i1],e)/(el*a2));
				R C=th-angle[k]; if(C>M_PI) C-=2*M_PI; if(C<-M_PI) C+=2*M_PI;
				R sum=w[i1]*dot(g1,g1)+w[i2]*dot(g2,g2)+w[i3]*dot(g3,g3)+w[i4]*dot(g4,g4);
				R al=ih2/stiff[k]; R lam=C/(sum+al);
				// sign: theta grows along +g with this orientation, checked numerically in coats.py
				if(lam>1e30||lam!=lam) continue;
				R big=.2/ (sum>0?sum:1.); if(lam>big) lam=big; if(lam<-big) lam=-big;
				x[i1]=x[i1]+g1*(lam*w[i1]); x[i2]=x[i2]+g2*(lam*w[i2]); x[i3]=x[i3]+g3*(lam*w[i3]); x[i4]=x[i4]+g4*(lam*w[i4]); }
			// tethers to the hook
			for(int k=0;k<nt;k++){ int i=tv[k]; V a={anchor[3*k],anchor[3*k+1],anchor[3*k+2]}; V d=x[i]-a; R l=len(d); if(l>tl[k]&&w[i]>0) x[i]=a+d*(tl[k]/l); }
			// contact between layers
			for(size_t k=0;k<pairs.size();k++){ int a=pairs[k].first,b=pairs[k].second; R ws=w[a]+w[b]; if(ws==0) continue;
				R tt=t0*.5*(thickscale[a]+thickscale[b]);
				V d=x[a]-x[b]; R l2=dot(d,d); if(l2>=tt*tt||l2<1e-18) continue; R l=std::sqrt(l2);
				V c=d*((tt-l)/(l*ws)*P->contact_soft); x[a]=x[a]+c*w[a]; x[b]=x[b]-c*w[b];
				V ra=x[a]-p[a],rb=x[b]-p[b],rel=ra-rb; V n=d*(1./l); rel=rel-n*dot(rel,n); rel=rel*(-P->friction/ws); x[a]=x[a]+rel*w[a]; x[b]=x[b]-rel*w[b]; }
			for(size_t k=0;k<spairs.size();k++){ int a=spairs[k].first,b=spairs[k].second; if(w[a]==0) continue;
				V q={solid[3*b],solid[3*b+1],solid[3*b+2]}; V d=x[a]-q; R rr=solid_r[b]+t0*.5; R l2=dot(d,d); if(l2>=rr*rr||l2<1e-18) continue; R l=std::sqrt(l2);
				x[a]=x[a]+d*((rr-l)/l); V rel=x[a]-p[a]; V n=d*(1./l); rel=rel-n*dot(rel,n); x[a]=x[a]-rel*P->friction; }
			for(int i=0;i<nv;i++) if(w[i]>0){
				R lim=wall_at(x[i].y); if(x[i].x<lim){ R pen=lim-x[i].x; x[i].x+=std::min(pen,.002); V rel=x[i]-p[i]; x[i].y-=rel.y*P->wall_friction; x[i].z-=rel.z*P->wall_friction; }
				if(x[i].x>P->push_x) x[i].x-=std::min(x[i].x-P->push_x,.0003);
				if(P->card_slope>0){ R dy=std::max(0.,std::max(P->card_y0-x[i].y,x[i].y-P->card_y1)), dz=std::max(0.,std::max(P->card_z0-x[i].z,x[i].z-P->card_z1));
					R l2=P->card_x+P->card_slope*std::sqrt(dy*dy+dz*dz); if(x[i].x>l2) x[i].x-=std::min(x[i].x-l2,.0004); }
			}
			for(int i=0;i<nv;i++) v[i]=(x[i]-p[i])*(1./h);
			// inner friction of the coating: neighbours share their speed
			if(P->visc>0){ static std::vector<V> sum; static std::vector<R> cnt; sum.assign(nv,V{0,0,0}); cnt.assign(nv,0.);
				for(int k=0;k<ne;k++){ int a=edge[2*k],b=edge[2*k+1]; R ma=w[a]>0?1./w[a]:0, mb=w[b]>0?1./w[b]:0; sum[a]=sum[a]+v[b]*mb; cnt[a]+=mb; sum[b]=sum[b]+v[a]*ma; cnt[b]+=ma; }
				for(int i=0;i<nv;i++) if(w[i]>0&&cnt[i]>0) v[i]=v[i]*(1.-P->visc)+sum[i]*(P->visc/cnt[i]); }
		}
		if(P->creep>0) for(int k=0;k<nh;k++){ if(std::fabs(angle[k])>2.2) continue; // a pressed fold keeps its set
			int i1=hinge[4*k],i2=hinge[4*k+1],i3=hinge[4*k+2],i4=hinge[4*k+3];
			V e=x[i2]-x[i1]; R el=len(e); V n1=cross(x[i1]-x[i3],x[i2]-x[i3]), n2=cross(x[i2]-x[i4],x[i1]-x[i4]);
			R th=std::atan2(dot(cross(n1,n2),e)/el,dot(n1,n2)); R C=th-angle[k]; if(C>M_PI||C<-M_PI) continue;
			if(C>P->yield) angle[k]+=(C-P->yield)*P->creep; else if(C<-P->yield) angle[k]+=(C+P->yield)*P->creep; }
	}
	for(int i=0;i<nv;i++){ pos[3*i]=x[i].x;pos[3*i+1]=x[i].y;pos[3*i+2]=x[i].z; vel[3*i]=v[i].x;vel[3*i+1]=v[i].y;vel[3*i+2]=v[i].z; }
	return (int)pairs.size();
}

extern "C" double fold_angle(const R* q, R* grad){
	V x[4]; for(int i=0;i<4;i++) x[i]={q[3*i],q[3*i+1],q[3*i+2]};
	V e=x[1]-x[0]; R el=len(e); V n1=cross(x[0]-x[2],x[1]-x[2]), n2=cross(x[1]-x[3],x[0]-x[3]); R a1=dot(n1,n1),a2=dot(n2,n2);
	V g3=n1*(el/a1), g4=n2*(el/a2);
	V g1=n1*(dot(x[2]-x[1],e)/(el*a1))+n2*(dot(x[3]-x[1],e)/(el*a2));
	V g2=n1*(-dot(x[2]-x[0],e)/(el*a1))+n2*(-dot(x[3]-x[0],e)/(el*a2));
	V g[4]={g1,g2,g3,g4}; for(int i=0;i<4;i++){grad[3*i]=g[i].x;grad[3*i+1]=g[i].y;grad[3*i+2]=g[i].z;}
	return std::atan2(dot(cross(n1,n2),e)/el,dot(n1,n2));
}

// Edges that pass through a face they do not belong to.
extern "C" int crossing(int nv, const R* pos, int ne, const int32_t* edge, int nf, const int32_t* face, R cell, uint8_t* hit){
	auto P=[&](int i){ return V{pos[3*i],pos[3*i+1],pos[3*i+2]}; };
	const int M=1<<18; std::vector<std::vector<int32_t>> grid(M);
	auto hc=[&](int a,int b,int c){ uint32_t q=(uint32_t)a*73856093u ^ (uint32_t)b*19349663u ^ (uint32_t)c*83492791u; return (int)(q&(M-1)); };
	auto fl=[&](R a){ return (int)std::floor(a/cell); };
	for(int f=0;f<nf;f++){ V a=P(face[3*f]),b=P(face[3*f+1]),c=P(face[3*f+2]);
		int x0=fl(std::min({a.x,b.x,c.x})),x1=fl(std::max({a.x,b.x,c.x})),y0=fl(std::min({a.y,b.y,c.y})),y1=fl(std::max({a.y,b.y,c.y})),z0=fl(std::min({a.z,b.z,c.z})),z1=fl(std::max({a.z,b.z,c.z}));
		for(int i=x0;i<=x1;i++)for(int j=y0;j<=y1;j++)for(int k=z0;k<=z1;k++) grid[hc(i,j,k)].push_back(f); }
	int n=0;
	for(int e=0;e<ne;e++){ int i=edge[2*e],j=edge[2*e+1]; V a=P(i),b=P(j),d=b-a; hit[e]=0;
		int x0=fl(std::min(a.x,b.x)),x1=fl(std::max(a.x,b.x)),y0=fl(std::min(a.y,b.y)),y1=fl(std::max(a.y,b.y)),z0=fl(std::min(a.z,b.z)),z1=fl(std::max(a.z,b.z));
		for(int q=x0;q<=x1&&!hit[e];q++)for(int r=y0;r<=y1&&!hit[e];r++)for(int s=z0;s<=z1&&!hit[e];s++) for(int f:grid[hc(q,r,s)]){
			int u=face[3*f],v=face[3*f+1],w=face[3*f+2]; if(u==i||v==i||w==i||u==j||v==j||w==j) continue;
			V A=P(u),e1=P(v)-A,e2=P(w)-A,h=cross(d,e2); R det=dot(e1,h); if(std::fabs(det)<1e-16) continue; V t=a-A; R uu=dot(t,h)/det; if(uu<0||uu>1) continue; V qq=cross(t,e1); R vv=dot(d,qq)/det; if(vv<0||uu+vv>1) continue; R tt=dot(e2,qq)/det; if(tt>0&&tt<1){ hit[e]=1; n++; break; } } }
	return n;
}

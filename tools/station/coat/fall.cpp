// Limp cloth under its own weight. Every triangle is woven: it hardly stretches along either thread, leans a little and
// buckles instead of being pushed together. Hinges carry the bending and keep the creases of wear. Layers meet face to
// face and edge to edge, at the thickness of rubbered cotton, so a coat that nobody fills lies flat on itself.
#include <algorithm>
#include <ctime>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <vector>
typedef double R;
struct V { R x,y,z; };
static inline V operator+(V a,V b){return {a.x+b.x,a.y+b.y,a.z+b.z};}
static inline V operator-(V a,V b){return {a.x-b.x,a.y-b.y,a.z-b.z};}
static inline V operator*(V a,R s){return {a.x*s,a.y*s,a.z*s};}
static inline R dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
static inline V cross(V a,V b){return {a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
static inline R len(V a){return std::sqrt(dot(a,a));}
static inline R clamp(R a,R lo,R hi){return a<lo?lo:a>hi?hi:a;}
static double now(){ return clock()/(double)CLOCKS_PER_SEC; }

struct Params {
	R dt; int32_t substeps, frames, every, led;			// every: substeps between looks at the neighbours; led: tethers held by a hand
	R gravity, drag, damp, visc, vmax;
	R thick, friction, push;							// push: the most that a contact moves in one step
	R stretch, press, shear;							// N/m along the threads, against them and across
	R yield, creep;
	R wall, wall_friction, cap_x, cap_y0, cap_y1, board_x, rail_x, rail_y;
	R limit, reach, margin;								// nothing further out than this, and how hard that is
};

// closest point of a triangle, as weights
static inline void nearest(V p,V a,V b,V c,R* w){
	V ab=b-a,ac=c-a,ap=p-a; R d1=dot(ab,ap),d2=dot(ac,ap); if(d1<=0&&d2<=0){w[0]=1;w[1]=w[2]=0;return;}
	V bp=p-b; R d3=dot(ab,bp),d4=dot(ac,bp); if(d3>=0&&d4<=d3){w[0]=w[2]=0;w[1]=1;return;}
	R vc=d1*d4-d3*d2; if(vc<=0&&d1>=0&&d3<=0){R v=d1/(d1-d3);w[0]=1-v;w[1]=v;w[2]=0;return;}
	V cp=p-c; R d5=dot(ab,cp),d6=dot(ac,cp); if(d6>=0&&d5<=d6){w[0]=w[1]=0;w[2]=1;return;}
	R vb=d5*d2-d1*d6; if(vb<=0&&d2>=0&&d6<=0){R v=d2/(d2-d6);w[0]=1-v;w[1]=0;w[2]=v;return;}
	R va=d3*d6-d5*d4; if(va<=0&&(d4-d3)>=0&&(d5-d6)>=0){R v=(d4-d3)/((d4-d3)+(d5-d6));w[0]=0;w[1]=1-v;w[2]=v;return;}
	R q=1./(va+vb+vc); w[1]=vb*q; w[2]=vc*q; w[0]=1-w[1]-w[2];
}
// closest points of two segments
static inline void nearest(V p1,V q1,V p2,V q2,R& s,R& t){
	V d1=q1-p1,d2=q2-p2,r=p1-p2; R a=dot(d1,d1),e=dot(d2,d2),f=dot(d2,r),c=dot(d1,r),b=dot(d1,d2),q=a*e-b*b;
	s=q>1e-14*a*e?clamp((b*f-c*e)/q,0,1):.5; t=(b*s+f)/e; if(t<0){t=0;s=clamp(-c/a,0,1);}else if(t>1){t=1;s=clamp((b-c)/a,0,1);}
}

static const int CELLS=1<<16;
static inline int hashed(int a,int b,int c){ uint32_t q=(uint32_t)a*73856093u^(uint32_t)b*19349663u^(uint32_t)c*83492791u; return (int)((q^(q>>15))&(CELLS-1)); }
// Balls in a grid, each in the cell of its middle. The few that are much larger than the rest are kept apart.
struct Balls {
	float cell,most; std::vector<int32_t> start,key,item,large; std::vector<float> x,y,z,r; std::vector<V> at; std::vector<float> size;
	int in(float a)const{ return (int)std::floor(a/cell); }
	void sort(float c,float cap){
		const int n=at.size(); cell=c; most=0; large.clear(); start.assign(CELLS+1,0); key.resize(n);
		for(int i=0;i<n;i++){ if(size[i]>cap){ large.push_back(i); key[i]=-1; continue; } most=std::max(most,size[i]); key[i]=hashed(in(at[i].x),in(at[i].y),in(at[i].z)); start[key[i]+1]++; }
		for(int i=0;i<CELLS;i++) start[i+1]+=start[i]; const int m=start[CELLS]; item.resize(m); x.resize(m); y.resize(m); z.resize(m); r.resize(m); std::vector<int32_t> f(start.begin(),start.end()-1);
		for(int i=0;i<n;i++) if(key[i]>=0){ int j=f[key[i]]++; item[j]=i; x[j]=at[i].x; y[j]=at[i].y; z[j]=at[i].z; r[j]=size[i]; } }
	template<class F> void near(V c,float reach,F found)const{
		const float cx=c.x,cy=c.y,cz=c.z,w=reach+most; int32_t hit[1024];
		for(int i:large){ V d=at[i]-c; float q=reach+size[i]; if(dot(d,d)<q*q) found(i); }
		for(int X=in(cx-w);X<=in(cx+w);X++)for(int Y=in(cy-w);Y<=in(cy+w);Y++)for(int Z=in(cz-w);Z<=in(cz+w);Z++){ int h=hashed(X,Y,Z);
			for(int from=start[h];from<start[h+1];from+=1024){ int n=0,to=std::min(start[h+1],from+1024);
				for(int j=from;j<to;j++){ const float dx=x[j]-cx,dy=y[j]-cy,dz=z[j]-cz,q=reach+r[j]; hit[n]=j; n+=dx*dx+dy*dy+dz*dz<q*q; }
				for(int k=0;k<n;k++){ int j=hit[k]; if(in(x[j])==X&&in(y[j])==Y&&in(z[j])==Z) found(item[j]); } } } }
};

struct Pair { int32_t a,b; };

// nv points of which the first nd can move; faces and edges beyond nfd and ned belong to things that stand still
extern "C" int fall(int nv,int nd,R* pos,R* vel,const R* w,
	int nf,int nfd,const int32_t* face,const R* weave,const R* area,const R* firm,	// weave: inverse of the flat triangle, 4 each
	const R* draw,																	// pressure on the outside of a face, N/m2
	int nh,const int32_t* hinge,const R* stiff,R* angle,
	int nt,const int32_t* tv,const R* anchor,const R* tl,
	int nk,const int32_t* tack,const R* tack_l,const R* tack_c,
	int ne,int ned,const int32_t* edge,const R* pad,								// pad: thickness of the cloth at a point
	const Params* P)
{
	std::vector<V> x(nv),p(nv),v(nv,V{0,0,0}),at(nv);
	for(int i=0;i<nv;i++){ x[i]={pos[3*i],pos[3*i+1],pos[3*i+2]}; if(i<nd) v[i]={vel[3*i],vel[3*i+1],vel[3*i+2]}; } p=x;
	const int S=P->substeps; const R h=P->dt/S,ih2=1./(h*h),t0=P->thick,far=t0+P->margin; int looks=0; double T[6]={0};
	R mean=0; for(int e=0;e<ne;e++) mean+=len(x[edge[2*e]]-x[edge[2*e+1]])/ne;
	std::vector<Pair> vt,ee; std::vector<char> stale(nv,1),odd; Balls B,E,F; for(Balls* o:{&B,&E,&F}){ const int n=o==&B?nv:o==&E?ne:nf; o->at.resize(n); o->size.assign(n,0.f); }
	auto wall_at=[&](R y){ R l=P->wall; if(y<P->cap_y0) l=std::max(l,P->board_x); else if(y<P->cap_y1) l=std::max(l,P->cap_x); if(y>P->rail_y) l=std::max(l,P->rail_x); return l+t0*.5; };
	// What has moved since it was last looked at looks for its neighbours again; the rest keep theirs.
	auto look=[&](){ double t1=now(); looks++;
		for(int i=0;i<nv;i++) B.at[i]=x[i];
		for(int e=0;e<ne;e++){ V a=x[edge[2*e]],b=x[edge[2*e+1]]; E.at[e]=(a+b)*.5; E.size[e]=len(a-b)*.5+1e-6; }
		for(int f=0;f<nf;f++){ V a=x[face[3*f]],b=x[face[3*f+1]],c=x[face[3*f+2]],m=(a+b+c)*(1./3.); F.at[f]=m; F.size[f]=std::sqrt(std::max({dot(a-m,a-m),dot(b-m,b-m),dot(c-m,c-m)}))+1e-6; }
		B.sort(1.5*mean,1.); E.sort(1.5*mean,1.1*mean); F.sort(1.5*mean,1.2*mean);
		auto off=[&](const int32_t* q,int n){ for(int j=0;j<n;j++) if(stale[q[j]]) return true; return false; };
		size_t k=0; for(const Pair& q:vt) if(!stale[q.a]&&!off(face+3*q.b,3)) vt[k++]=q; vt.resize(k);
		k=0; for(const Pair& q:ee) if(!off(edge+2*q.a,2)&&!off(edge+2*q.b,2)) ee[k++]=q; ee.resize(k);
		auto touch=[&](int i,int f){ if(i>=nd&&f>=nfd) return; const int a=face[3*f],b=face[3*f+1],c=face[3*f+2]; if(a==i||b==i||c==i) return; R u[3]; nearest(x[i],x[a],x[b],x[c],u); V q=x[i]-(x[a]*u[0]+x[b]*u[1]+x[c]*u[2]); if(dot(q,q)<far*far) vt.push_back({i,f}); };
		for(int i=0;i<nv;i++) if(stale[i]) F.near(x[i],far,[&](int f){ touch(i,f); });
		for(int f=0;f<nf;f++) if(off(face+3*f,3)) B.near(F.at[f],far+F.size[f],[&](int i){ if(!stale[i]) touch(i,f); });
		for(int e=0;e<ne;e++) if(off(edge+2*e,2)){ const int a=edge[2*e],b=edge[2*e+1]; E.near(E.at[e],far+E.size[e],[&](int g){
			if(g==e||(e>=ned&&g>=ned)) return; const int c=edge[2*g],d=edge[2*g+1]; if(a==c||a==d||b==c||b==d||(g<e&&(stale[c]||stale[d]))) return;
			R s,t; nearest(x[a],x[b],x[c],x[d],s,t); V r=x[a]+(x[b]-x[a])*s-x[c]-(x[d]-x[c])*t; if(dot(r,r)<far*far) ee.push_back({std::min(e,g),std::max(e,g)}); }); }
		for(int i=0;i<nv;i++) if(stale[i]) at[i]=x[i]; T[0]+=now()-t1; };
	std::vector<char> hot; std::vector<V> acc; std::vector<R> cnt; const R slack=P->margin*P->margin*.09; double T0=now(); int64_t moved=0;
	const R kt[3]={P->stretch,P->press,P->shear};
	for(int f=0;f<P->frames;f++){
		for(int s=0;s<S;s++){
			if((f||s)&&s%P->every==0){ int n=0; for(int i=0;i<nd;i++){ V d=x[i]-at[i]; stale[i]=dot(d,d)>slack; n+=stale[i]; } for(int i=nd;i<nv;i++) stale[i]=0; moved+=n; if(n) look(); } else if(!f&&!s) look();
			const R keep=std::max(0.,1.-P->damp*h);
			if(P->drag>0){ acc.assign(nd,V{0,0,0});
				for(int k=0;k<nfd;k++){ int a=face[3*k],b=face[3*k+1],c=face[3*k+2]; V n=cross(x[b]-x[a],x[c]-x[a]); R l=len(n); if(l<1e-12) continue; n=n*(1./l); V fr=n*(-(dot(n,(v[a]+v[b]+v[c])*(1./3.))*P->drag+draw[k])*l*.5/3.); acc[a]=acc[a]+fr; acc[b]=acc[b]+fr; acc[c]=acc[c]+fr; }
				for(int i=0;i<nd;i++) v[i]=v[i]+acc[i]*(w[i]*h); }
			for(int i=0;i<nd;i++){ p[i]=x[i]; if(w[i]<=0) continue; v[i]=v[i]*keep; v[i].y-=P->gravity*h; R sp=len(v[i]); if(sp>P->vmax) v[i]=v[i]*(P->vmax/sp); x[i]=x[i]+v[i]*h; }
			double t1=now();
			// the threads
			for(int k=0;k<nfd;k++){ int a=face[3*k],b=face[3*k+1],c=face[3*k+2]; const R* m=weave+4*k; R wa=w[a],wb=w[b],wc=w[c],q=1./(area[k]*firm[k]);
				for(int d=0;d<2;d++){ R pb=m[d],pc=m[2+d],pa=-pb-pc; V G=x[a]*pa+x[b]*pb+x[c]*pc; R l=len(G); if(l<1e-9) continue; R C=l-1.; R sum=wa*pa*pa+wb*pb*pb+wc*pc*pc; V n=G*(-C/(l*(sum+q*ih2/(C>0?kt[0]:kt[1])))); x[a]=x[a]+n*(wa*pa); x[b]=x[b]+n*(wb*pb); x[c]=x[c]+n*(wc*pc); }
				V U=x[a]*(-m[0]-m[2])+x[b]*m[0]+x[c]*m[2],W=x[a]*(-m[1]-m[3])+x[b]*m[1]+x[c]*m[3]; R C=dot(U,W); V gb=W*m[0]+U*m[1],gc=W*m[2]+U*m[3],ga=(gb+gc)*-1.; R sum=wa*dot(ga,ga)+wb*dot(gb,gb)+wc*dot(gc,gc); R l=-C/(sum+q*ih2/kt[2]); x[a]=x[a]+ga*(l*wa); x[b]=x[b]+gb*(l*wb); x[c]=x[c]+gc*(l*wc); }
			double t2=now(); T[1]+=t2-t1;
			// bending
			for(int k=0;k<nh;k++){ int i1=hinge[4*k],i2=hinge[4*k+1],i3=hinge[4*k+2],i4=hinge[4*k+3]; V e=x[i2]-x[i1]; R el=len(e); if(el<1e-9) continue;
				V n1=cross(x[i1]-x[i3],x[i2]-x[i3]),n2=cross(x[i2]-x[i4],x[i1]-x[i4]); R a1=dot(n1,n1),a2=dot(n2,n2); if(a1<1e-18||a2<1e-18) continue;
				R C=std::atan2(dot(cross(n1,n2),e)/el,dot(n1,n2))-angle[k]; if(C>M_PI) C-=2*M_PI; if(C<-M_PI) C+=2*M_PI;
				V g3=n1*(el/a1),g4=n2*(el/a2),g1=n1*(dot(x[i3]-x[i2],e)/(el*a1))+n2*(dot(x[i4]-x[i2],e)/(el*a2)),g2=n1*(-dot(x[i3]-x[i1],e)/(el*a1))+n2*(-dot(x[i4]-x[i1],e)/(el*a2));
				R sum=w[i1]*dot(g1,g1)+w[i2]*dot(g2,g2)+w[i3]*dot(g3,g3)+w[i4]*dot(g4,g4); if(sum<=0) continue; R l=clamp(C/(sum+ih2/stiff[k]),-.2/sum,.2/sum); if(l!=l) continue;
				x[i1]=x[i1]+g1*(l*w[i1]); x[i2]=x[i2]+g2*(l*w[i2]); x[i3]=x[i3]+g3*(l*w[i3]); x[i4]=x[i4]+g4*(l*w[i4]); }
			double t3=now(); T[2]+=t3-t2;
			// tethers to the hook, and places that stick or are sewn together
			for(int k=0;k<nt;k++){ int i=tv[k]; if(w[i]<=0) continue; V a={anchor[3*k],anchor[3*k+1],anchor[3*k+2]},d=x[i]-a; R l=len(d); if(l>tl[k]) x[i]=k<nt-P->led?a+d*(tl[k]/l):x[i]-d*(std::min(l-tl[k],P->push)/l); }
			for(int k=0;k<nk;k++){ int a=tack[2*k],b=tack[2*k+1]; V d=x[a]-x[b]; R l=len(d); if(l<=tack_l[k]||l<1e-9) continue; d=d*((tack_l[k]-l)/(l*(w[a]+w[b]+tack_c[k]*ih2))); x[a]=x[a]+d*w[a]; x[b]=x[b]-d*w[b]; }
			// layers
			const int nvt=vt.size(),all=nvt+ee.size(); hot.resize(all);
			for(int k=0;k<all;k++){
				if(k<nvt){ int i=vt[k].a; const int32_t* A=face+3*vt[k].b; R tt=t0*.5*(pad[i]+pad[A[0]]); R u[3]; nearest(x[i],x[A[0]],x[A[1]],x[A[2]],u); V d=x[i]-(x[A[0]]*u[0]+x[A[1]]*u[1]+x[A[2]]*u[2]); hot[k]=dot(d,d)<tt*tt*1.21; }
				else{ const int32_t *A=edge+2*ee[k-nvt].a,*C=edge+2*ee[k-nvt].b; R tt=t0*.5*(pad[A[0]]+pad[C[0]]); R s,t; nearest(x[A[0]],x[A[1]],x[C[0]],x[C[1]],s,t); V d=x[A[0]]*(1-s)+x[A[1]]*s-x[C[0]]*(1-t)-x[C[1]]*t; hot[k]=dot(d,d)<tt*tt*1.21; } }
			auto part=[&](const int* id,const R* c,int n,R tt){ // c: weights, positive on one side and negative on the other
				V d={0,0,0}; R W=0; for(int j=0;j<n;j++){ d=d+x[id[j]]*c[j]; W+=c[j]*c[j]*w[id[j]]; } R l=len(d); if(l>=tt||l<1e-9||W<=0) return; V m=d*(1./l); R deep=std::min(tt-l,P->push),q=deep/W;
				V r={0,0,0}; for(int j=0;j<n;j++) r=r+(x[id[j]]-p[id[j]])*c[j]; r=r-m*dot(r,m); R rl=len(r); R g=rl>1e-12?std::min(1.,P->friction*deep/rl)/W:0.;
				for(int j=0;j<n;j++){ int i=id[j]; if(w[i]<=0) continue; x[i]=x[i]+m*(q*c[j]*w[i])-r*(g*c[j]*w[i]); } };
			for(int k=0;k<all;k++) if(hot[k]){
				if(k<nvt){ int i=vt[k].a; const int32_t* A=face+3*vt[k].b; R u[3]; nearest(x[i],x[A[0]],x[A[1]],x[A[2]],u); int id[4]={i,A[0],A[1],A[2]}; R c[4]={1,-u[0],-u[1],-u[2]}; part(id,c,4,t0*.5*(pad[i]+pad[A[0]])); }
				else{ const int32_t *A=edge+2*ee[k-nvt].a,*C=edge+2*ee[k-nvt].b; R s,t; nearest(x[A[0]],x[A[1]],x[C[0]],x[C[1]],s,t); int id[4]={A[0],A[1],C[0],C[1]}; R c[4]={1-s,s,t-1,-t}; part(id,c,4,t0*.5*(pad[A[0]]+pad[C[0]])); } }
			T[3]+=now()-t3;
			for(int i=0;i<nd;i++) if(w[i]>0){ R l=wall_at(x[i].y); if(x[i].x<l){ R deep=l-x[i].x; x[i].x+=std::min(deep,.0008); V r=x[i]-p[i]; R rl=std::hypot(r.y,r.z); if(rl>1e-12){ R g=std::min(1.,P->wall_friction*deep/rl); x[i].y-=r.y*g; x[i].z-=r.z*g; } } if(x[i].x>P->limit) x[i].x-=std::min(x[i].x-P->limit,P->reach); }
			for(int i=0;i<nd;i++) v[i]=(x[i]-p[i])*(1./h);
			if(P->visc>0){ acc.assign(nd,V{0,0,0}); cnt.assign(nd,0.); for(int k=0;k<ned;k++){ int a=edge[2*k],b=edge[2*k+1]; R ma=w[a]>0?1./w[a]:0,mb=w[b]>0?1./w[b]:0; acc[a]=acc[a]+v[b]*mb; cnt[a]+=mb; acc[b]=acc[b]+v[a]*ma; cnt[b]+=ma; } for(int i=0;i<nd;i++) if(w[i]>0&&cnt[i]>0) v[i]=v[i]*(1.-P->visc)+acc[i]*(P->visc/cnt[i]); }
		}
		if(P->creep>0) for(int k=0;k<nh;k++){ int i1=hinge[4*k],i2=hinge[4*k+1],i3=hinge[4*k+2],i4=hinge[4*k+3]; V e=x[i2]-x[i1]; R el=len(e); V n1=cross(x[i1]-x[i3],x[i2]-x[i3]),n2=cross(x[i2]-x[i4],x[i1]-x[i4]); R C=std::atan2(dot(cross(n1,n2),e)/el,dot(n1,n2))-angle[k]; if(C>M_PI||C<-M_PI) continue; if(C>P->yield) angle[k]+=(C-P->yield)*P->creep; else if(C<-P->yield) angle[k]+=(C+P->yield)*P->creep; }
	}
	if(getenv("FALL")) fprintf(stderr,"   all %.1f looks %d of %d (moved %.4f large %d %d) %.1f threads %.1f bend %.1f layers %.1f\n",now()-T0,looks,P->frames*S,moved/(double)std::max(1,looks)/nv,(int)E.large.size(),(int)F.large.size(),T[0],T[1],T[2],T[3]);
	for(int i=0;i<nd;i++){ pos[3*i]=x[i].x;pos[3*i+1]=x[i].y;pos[3*i+2]=x[i].z; vel[3*i]=v[i].x;vel[3*i+1]=v[i].y;vel[3*i+2]=v[i].z; }
	return vt.size()+ee.size();
}

// Edges that pass through a face they do not belong to.
extern "C" int crossing(int nv,const R* pos,int ne,const int32_t* edge,int nf,const int32_t* face,uint8_t* hit){
	auto P=[&](int i){ return V{pos[3*i],pos[3*i+1],pos[3*i+2]}; }; Balls F; F.at.resize(nf); F.size.resize(nf); R mean=0;
	for(int f=0;f<nf;f++){ V a=P(face[3*f]),b=P(face[3*f+1]),c=P(face[3*f+2]),m=(a+b+c)*(1./3.); F.at[f]=m; F.size[f]=std::sqrt(std::max({dot(a-m,a-m),dot(b-m,b-m),dot(c-m,c-m)}))+1e-6; mean+=F.size[f]/nf; }
	F.sort(3.*mean,3.*mean); int n=0;
	for(int e=0;e<ne;e++){ int i=edge[2*e],j=edge[2*e+1]; V a=P(i),b=P(j),d=b-a; hit[e]=0;
		F.near((a+b)*.5,len(d)*.5,[&](int f){ if(hit[e]) return; int u=face[3*f],v=face[3*f+1],w=face[3*f+2]; if(u==i||v==i||w==i||u==j||v==j||w==j) return;
			V A=P(u),e1=P(v)-A,e2=P(w)-A,m=cross(d,e2); R det=dot(e1,m); if(std::fabs(det)<1e-16) return; V t=a-A; R uu=dot(t,m)/det; if(uu<0||uu>1) return; V qq=cross(t,e1); R vv=dot(d,qq)/det; if(vv<0||uu+vv>1) return; R tt=dot(e2,qq)/det; if(tt>0&&tt<1) hit[e]=1; }); n+=hit[e]; }
	return n;
}

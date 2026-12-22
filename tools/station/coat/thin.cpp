// Thins a drape to fewer faces. Points are only removed, never moved, and the
// place and normal of every removed point are checked against what is left.
#include <cmath>
#include <cstdint>
#include <vector>
#include <queue>
#include <algorithm>
#include <map>
#include <set>
typedef double R;
struct V3{R x,y,z;}; struct V2{R x,y;};
static inline V3 operator-(V3 a,V3 b){return{a.x-b.x,a.y-b.y,a.z-b.z};}
static inline V3 operator+(V3 a,V3 b){return{a.x+b.x,a.y+b.y,a.z+b.z};}
static inline V3 operator*(V3 a,R s){return{a.x*s,a.y*s,a.z*s};}
static inline R dot(V3 a,V3 b){return a.x*b.x+a.y*b.y+a.z*b.z;}
static inline V3 cross(V3 a,V3 b){return{a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x};}
static inline R area2(V2 a,V2 b,V2 c){return (b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x);}
struct Face{int v[3];bool live;std::vector<int> in;};
struct Mesh{
	int nu,np; std::vector<V2> uv; std::vector<V3> p,n; std::vector<int> part; std::vector<Face> f; std::vector<std::vector<int>> star; // faces round a particle
	std::vector<std::vector<int>> chain; // neighbours along a seam or border
	std::vector<char> locked, dead; R lambda;
	R miss(const Face& a,int q)const{ // squared error of original point q inside face a
		V2 A=uv[a.v[0]],B=uv[a.v[1]],C=uv[a.v[2]],Q=uv[q]; R d=area2(A,B,C); if(std::fabs(d)<1e-14) return 1e3;
		R u=area2(Q,B,C)/d,v=area2(A,Q,C)/d,w=1-u-v; u=std::max(0.,u);v=std::max(0.,v);w=std::max(0.,w); R s=u+v+w; u/=s;v/=s;w/=s;
		V3 e=p[part[a.v[0]]]*u+p[part[a.v[1]]]*v+p[part[a.v[2]]]*w-p[part[q]]; V3 m=n[a.v[0]]*u+n[a.v[1]]*v+n[a.v[2]]*w; R l=std::sqrt(dot(m,m)); if(l<1e-9) return 1e3; m=m*(1./l)-n[q];
		return dot(e,e)+lambda*lambda*dot(m,m); }
	R outside(const Face& a,int q)const{ V2 A=uv[a.v[0]],B=uv[a.v[1]],C=uv[a.v[2]],Q=uv[q]; R d=area2(A,B,C); if(std::fabs(d)<1e-14) return 1e3; R u=area2(Q,B,C)/d,v=area2(A,Q,C)/d,w=1-u-v; return -std::min(u,std::min(v,w)); }
	bool plan(int i,int j,std::vector<Face>& made,std::vector<int>& gone,R& cost){
		// which copy of j follows each copy of i
		std::vector<std::pair<int,int>> to; int shared=0; std::vector<int> opp;
		for(int k:star[i]){ const Face& a=f[k]; int ui=-1,uj=-1,uo=-1; for(int c=0;c<3;c++){ int q=a.v[c]; if(part[q]==i) ui=q; else if(part[q]==j) uj=q; else uo=q; } if(uj>=0){ shared++; bool have=false; for(auto&t:to) if(t.first==ui){ if(t.second!=uj) return false; have=true; } if(!have) to.push_back({ui,uj}); if(uo>=0) opp.push_back(part[uo]); } }
		if(!shared) return false;
		// link condition
		std::set<int> ni,nj; for(int k:star[i]) for(int c=0;c<3;c++) ni.insert(part[f[k].v[c]]); for(int k:star[j]) for(int c=0;c<3;c++) nj.insert(part[f[k].v[c]]);
		int common=0; for(int q:ni) if(q!=i&&q!=j&&nj.count(q)) common++; std::sort(opp.begin(),opp.end()); int un=std::unique(opp.begin(),opp.end())-opp.begin(); if(common!=un) return false;
		made.clear(); gone.clear(); R before=0; std::vector<int> pts;
		for(int k:star[i]){ const Face& a=f[k]; bool has=false; for(int c=0;c<3;c++) if(part[a.v[c]]==j) has=true; gone.push_back(k); for(int q:a.in){ before+=miss(a,q); pts.push_back(q); }
			if(has) continue; Face b; b.live=true; for(int c=0;c<3;c++){ int q=a.v[c]; if(part[q]==i){ int w=-1; for(auto&t:to) if(t.first==q) w=t.second; if(w<0) return false; q=w; } b.v[c]=q; }
			R was=area2(uv[a.v[0]],uv[a.v[1]],uv[a.v[2]]), now=area2(uv[b.v[0]],uv[b.v[1]],uv[b.v[2]]); if(was*now<=0||std::fabs(now)<4e-7) return false;
			V2 A=uv[b.v[0]],B=uv[b.v[1]],C=uv[b.v[2]]; R l=std::max({(A.x-B.x)*(A.x-B.x)+(A.y-B.y)*(A.y-B.y),(C.x-B.x)*(C.x-B.x)+(C.y-B.y)*(C.y-B.y),(A.x-C.x)*(A.x-C.x)+(A.y-C.y)*(A.y-C.y)}); if(std::fabs(now)/l<.10) return false; if(l>.055*.055) return false;
			V3 m0=cross(p[part[a.v[1]]]-p[part[a.v[0]]],p[part[a.v[2]]]-p[part[a.v[0]]]), m1=cross(p[part[b.v[1]]]-p[part[b.v[0]]],p[part[b.v[2]]]-p[part[b.v[0]]]); R l0=std::sqrt(dot(m0,m0)),l1=std::sqrt(dot(m1,m1)); if(l1<1e-12||dot(m0,m1)<.35*l0*l1) return false;
			made.push_back(b); }
		if(made.empty()) return false;
		for(auto&t:to) pts.push_back(t.first);
		R after=0; for(int q:pts){ int best=-1; R lo=1e9; int side=0; // stay on the same panel
			for(size_t b=0;b<made.size();b++){ if(panel[made[b].v[0]]!=panel[q]) continue; R o=outside(made[b],q); if(o<lo){lo=o;best=b;} } (void)side; if(best<0) return false; if(lo>.6) return false; made[best].in.push_back(q); after+=miss(made[best],q); }
		cost=std::max(0.,after-before); return true; }
	std::vector<int> panel;
};
extern "C" int thin(int nu,const R* uv,const int32_t* part,const int32_t* panel,const R* nrm,int np,const R* pos,int nf,const int32_t* face,int target,R lambda,R limit,int32_t* out){
	Mesh m; m.nu=nu;m.np=np;m.lambda=lambda; for(int i=0;i<nu;i++){ m.uv.push_back({uv[2*i],uv[2*i+1]}); m.part.push_back(part[i]); m.panel.push_back(panel[i]); m.n.push_back({nrm[3*i],nrm[3*i+1],nrm[3*i+2]}); } for(int i=0;i<np;i++) m.p.push_back({pos[3*i],pos[3*i+1],pos[3*i+2]});
	m.star.resize(np); m.chain.resize(np); m.locked.assign(np,0); m.dead.assign(np,0); std::map<std::pair<int,int>,int> count;
	for(int k=0;k<nf;k++){ Face a; a.live=true; for(int c=0;c<3;c++){ a.v[c]=face[3*k+c]; m.star[part[a.v[c]]].push_back(k); } for(int c=0;c<3;c++){ int x=a.v[c],y=a.v[(c+1)%3]; count[{std::min(x,y),std::max(x,y)}]++; } m.f.push_back(a); }
	std::vector<std::set<int>> ch(np); for(auto&e:count) if(e.second==1){ int a=part[e.first.first],b=part[e.first.second]; ch[a].insert(b); ch[b].insert(a); }
	for(int i=0;i<np;i++) m.chain[i].assign(ch[i].begin(),ch[i].end());
	// ends of seams and corners of panels stay
	for(int i=0;i<np;i++) if(!m.chain[i].empty()){ if(m.chain[i].size()!=2){ m.locked[i]=1; continue; } V3 a=m.p[i]-m.p[m.chain[i][0]],b=m.p[m.chain[i][1]]-m.p[i]; if(dot(a,b)<.25*std::sqrt(dot(a,a)*dot(b,b))) m.locked[i]=1; }
	std::vector<std::vector<int>> copies(np); for(int i=0;i<nu;i++) copies[part[i]].push_back(i);
	for(int i=0;i<np;i++) if(m.chain[i].size()==2) for(int u:copies[i]){ // corners in the flat pattern
		std::vector<int> nb; for(auto it=m.star[i].begin();it!=m.star[i].end();++it){ const Face&a=m.f[*it]; for(int c=0;c<3;c++) if(a.v[c]==u) for(int d=1;d<3;d++){ int w=a.v[(c+d)%3]; if(count[{std::min(u,w),std::max(u,w)}]==1) nb.push_back(w); } }
		if(nb.size()==2){ V2 A=m.uv[nb[0]],B=m.uv[u],C=m.uv[nb[1]]; R x=(B.x-A.x)*(C.x-B.x)+(B.y-A.y)*(C.y-B.y), l=std::hypot(B.x-A.x,B.y-A.y)*std::hypot(C.x-B.x,C.y-B.y); if(x<.8*l) m.locked[i]=1; } }
	std::vector<int> stamp(np,0); struct Q{R c;int i,j,s;bool operator<(const Q&o)const{ return c!=o.c?c>o.c:(i!=o.i?i>o.i:j>o.j); }}; std::priority_queue<Q> heap; std::vector<Face> made; std::vector<int> gone; R cost;
	auto best=[&](int i){ if(m.dead[i]||m.locked[i]) return; std::vector<int> cand; if(m.chain[i].size()==2) cand=m.chain[i]; else { std::set<int> s; for(int k:m.star[i]) for(int c=0;c<3;c++) if(m.part[m.f[k].v[c]]!=i) s.insert(m.part[m.f[k].v[c]]); cand.assign(s.begin(),s.end()); }
		R lo=1e9; int to=-1; for(int j:cand) if(m.plan(i,j,made,gone,cost)&&cost<lo){ lo=cost; to=j; } if(to>=0) heap.push({lo,i,to,stamp[i]}); };
	for(int i=0;i<np;i++) best(i);
	int live=nf; while(live>target&&!heap.empty()){ Q q=heap.top(); heap.pop(); if(m.dead[q.i]||m.dead[q.j]||q.s!=stamp[q.i]) continue; if(q.c>limit) break; if(!m.plan(q.i,q.j,made,gone,cost)){ stamp[q.i]++; continue; } if(cost>q.c*1.0001+1e-15){ heap.push({cost,q.i,q.j,stamp[q.i]}); continue; }
		std::set<int> ring; for(int k:gone){ m.f[k].live=false; live--; for(int c=0;c<3;c++){ int w=m.part[m.f[k].v[c]]; ring.insert(w); auto&s=m.star[w]; s.erase(std::remove(s.begin(),s.end(),k),s.end()); } }
		for(auto&a:made){ int k=m.f.size(); m.f.push_back(a); live++; for(int c=0;c<3;c++) m.star[m.part[a.v[c]]].push_back(k); }
		if(m.chain[q.i].size()==2){ int a=m.chain[q.i][0],b=m.chain[q.i][1]; int o=a==q.j?b:a; for(int&w:m.chain[o]) if(w==q.i) w=q.j; for(int&w:m.chain[q.j]) if(w==q.i) w=o; }
		m.dead[q.i]=1; ring.erase(q.i); for(int w:ring){ stamp[w]++; best(w); } }
	int c=0; for(auto&a:m.f) if(a.live){ for(int k=0;k<3;k++) out[3*c+k]=a.v[k]; c++; } return c;
}

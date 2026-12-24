// Cloth of house_set.py: points on threads, pulled down, off the wall and off one another.
#include <cmath>
#include <vector>
#include <cstdint>
#include <algorithm>
#include <unordered_map>
typedef double R;
extern "C" void drape(int n,R* x,R* v,const R* w,const int32_t* group,const R* worn,const R* thick,
	int nc,const int32_t* a,const int32_t* b,const R* rest,const R* give,const int32_t* oneway,
	int np,const int32_t* pin,const R* from,const R* to,
	int steps,R dt,R g,R drag,R rub,const R* planes,int nplanes,int refresh){
	std::vector<R> old(3*n);
	std::vector<int> pa,pb; std::vector<R> pd;
	R reach=0; for(int i=0;i<n;i++) reach=std::max(reach,thick[i]);
	const R margin=.006, cell=reach+margin;
	std::vector<int> order(n),start; const int H=1<<17; std::vector<int> key(n);
	auto h=[&](int i,int j,int k){ return (int)(((uint32_t)i*73856093u^(uint32_t)j*19349663u^(uint32_t)k*83492791u)&(H-1)); };
	for(int s=0;s<steps;s++){
		R t=(s+1.)/steps; t=t*t*(3-2*t);
		R keep=std::exp(-drag*dt);
		for(int i=0;i<n;i++){ if(w[i]==0) { for(int k=0;k<3;k++) old[3*i+k]=x[3*i+k]; continue; }
			v[3*i+1]-=g*dt;
			for(int k=0;k<3;k++){ R q=v[3*i+k]*keep; q=std::max(-2.5,std::min(2.5,q)); old[3*i+k]=x[3*i+k]; x[3*i+k]+=q*dt; } }
		for(int q=0;q<np;q++) for(int k=0;k<3;k++) x[3*pin[q]+k]=from[3*q+k]+(to[3*q+k]-from[3*q+k])*t;
		if(s%refresh==0){
			start.assign(H+1,0); for(int i=0;i<n;i++){ key[i]=h((int)std::floor(x[3*i]/cell),(int)std::floor(x[3*i+1]/cell),(int)std::floor(x[3*i+2]/cell)); start[key[i]+1]++; }
			for(int i=0;i<H;i++) start[i+1]+=start[i]; std::vector<int> f(start.begin(),start.end()-1); for(int i=0;i<n;i++) order[f[key[i]]++]=i;
			pa.clear();pb.clear();pd.clear();
			for(int i=0;i<n;i++){ int c[3]; for(int k=0;k<3;k++) c[k]=(int)std::floor(x[3*i+k]/cell);
				int seen[27],ns=0;
				for(int p=-1;p<2;p++) for(int q=-1;q<2;q++) for(int r=-1;r<2;r++){ int z=h(c[0]+p,c[1]+q,c[2]+r); bool dup=false; for(int m=0;m<ns;m++) if(seen[m]==z) dup=true; if(dup) continue; seen[ns++]=z;
					for(int m=start[z];m<start[z+1];m++){ int j=order[m]; if(j<=i||w[i]+w[j]==0) continue;
						R d=0; for(int k=0;k<3;k++){ R e=x[3*i+k]-x[3*j+k]; d+=e*e; } R want=.5*(thick[i]+thick[j]); if(d>(want+margin)*(want+margin)) continue;
						if(group[i]==group[j]){ R o=0; for(int k=0;k<3;k++){ R e=worn[3*i+k]-worn[3*j+k]; o+=e*e; } o=std::sqrt(o)*.80; want=std::min(want,o); }
						if(want<.002) continue; pa.push_back(i);pb.push_back(j);pd.push_back(want); } } }
		}
		for(int c=0;c<nc;c++){ int i=a[c],j=b[c]; R d[3],l=0; for(int k=0;k<3;k++){ d[k]=x[3*i+k]-x[3*j+k]; l+=d[k]*d[k]; } l=std::sqrt(l)+1e-12; R e=l-rest[c]; if(oneway[c]&&e<0) continue; R u=-e/(w[i]+w[j]+give[c]/(dt*dt))/l; for(int k=0;k<3;k++){ x[3*i+k]+=u*w[i]*d[k]; x[3*j+k]-=u*w[j]*d[k]; } }
		for(size_t c=0;c<pa.size();c++){ int i=pa[c],j=pb[c]; R d[3],l=0; for(int k=0;k<3;k++){ d[k]=x[3*i+k]-x[3*j+k]; l+=d[k]*d[k]; } if(l>=pd[c]*pd[c]) continue; l=std::sqrt(l)+1e-9; R deep=pd[c]-l; R sum=w[i]+w[j]; R u=.6*deep/sum/l;
			for(int k=0;k<3;k++){ x[3*i+k]+=u*w[i]*d[k]; x[3*j+k]-=u*w[j]*d[k]; }
			R m[3],dn=0; for(int k=0;k<3;k++){ m[k]=(x[3*i+k]-old[3*i+k])-(x[3*j+k]-old[3*j+k]); dn+=m[k]*d[k]/l; } R tl=0; for(int k=0;k<3;k++){ m[k]-=dn*d[k]/l; tl+=m[k]*m[k]; } tl=std::sqrt(tl)+1e-12; R f=std::min(1.,rub*deep/tl)/sum; for(int k=0;k<3;k++){ x[3*i+k]-=f*w[i]*m[k]; x[3*j+k]+=f*w[j]*m[k]; } }
		for(int p=0;p<nplanes;p++){ const R* P=planes+4*p; for(int i=0;i<n;i++){ if(w[i]==0) continue; R d=P[0]*x[3*i]+P[1]*x[3*i+1]+P[2]*x[3*i+2]-P[3]; if(d>=0) continue; for(int k=0;k<3;k++) x[3*i+k]-=d*P[k]; for(int k=0;k<3;k++){ R m=x[3*i+k]-old[3*i+k]; if(P[k]==0) x[3*i+k]-=m*.35; } } }
		for(int i=0;i<n;i++) for(int k=0;k<3;k++) v[3*i+k]=(x[3*i+k]-old[3*i+k])/dt;
	}
}

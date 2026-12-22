/* The inner loops of stratus.py: a cloud deck in metres, seen from the
 * station window, marched along every line of sight.
 *
 * x is east, y up, z south. The eye stands at the origin, 1.5 m over the lot.
 * gcc -O3 -march=native -ffast-math -fopenmp -shared -fPIC stratus.c -o stratus.so -lm
 */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define LANES 16
#define V for (int l=0; l<LANES; l++)
typedef float vf[LANES] __attribute__((aligned(64)));

static inline uint32_t mix3(int32_t x, int32_t y, int32_t z, uint32_t s) {
	uint32_t h = (uint32_t)x*0x8da6b343u ^ (uint32_t)y*0xd8163841u ^ (uint32_t)z*0xcb1ab31fu ^ s;
	h ^= h>>13; h *= 0x5bd1e995u; h ^= h>>15; h *= 0x2c1b3c6du; h ^= h>>12;
	return h;
}
static inline float slope(uint32_t h, float x, float y, float z) {
	float a = (float)(int32_t)(h&1023u)-511.5f;
	float b = (float)(int32_t)((h>>10)&1023u)-511.5f;
	float c = (float)(int32_t)((h>>20)&1023u)-511.5f;
	return (a*x+b*y+c*z)*(1.f/420.f);
}
static inline float ease(float t) { return t*t*t*(t*(t*6.f-15.f)+10.f); }
static inline float lerpf(float a, float b, float t) { return a+(b-a)*t; }
static inline float clampf(float x, float a, float b) { return fminf(fmaxf(x,a),b); }
static inline float smooth(float a, float b, float x) {
	float t = clampf((x-a)/(b-a),0.f,1.f);
	return t*t*(3.f-2.f*t);
}

/* Gradient noise, about -1 to 1. */
static inline float noise3(float x, float y, float z, uint32_t s) {
	float fx = floorf(x), fy = floorf(y), fz = floorf(z);
	int32_t ix = (int32_t)fx, iy = (int32_t)fy, iz = (int32_t)fz;
	x -= fx; y -= fy; z -= fz;
	float u = ease(x), v = ease(y), w = ease(z);
	float a = slope(mix3(ix,iy,iz,s),x,y,z), b = slope(mix3(ix+1,iy,iz,s),x-1.f,y,z);
	float c = slope(mix3(ix,iy+1,iz,s),x,y-1.f,z), d = slope(mix3(ix+1,iy+1,iz,s),x-1.f,y-1.f,z);
	float e = slope(mix3(ix,iy,iz+1,s),x,y,z-1.f), f = slope(mix3(ix+1,iy,iz+1,s),x-1.f,y,z-1.f);
	float g = slope(mix3(ix,iy+1,iz+1,s),x,y-1.f,z-1.f), h = slope(mix3(ix+1,iy+1,iz+1,s),x-1.f,y-1.f,z-1.f);
	return lerpf(lerpf(lerpf(a,b,u),lerpf(c,d,u),v),lerpf(lerpf(e,f,u),lerpf(g,h,u),v),w);
}

/* What the weather is like. Filled in by stratus.py. */
typedef struct {
	float base, swell, roll;	/* height of the deck and how far it sags */
	float soft, bite;			/* depth of its lower edge, and how torn it is */
	float thick;				/* extinction inside, per metre */
	float rag_low, rag_high;	/* the scud under it */
	float rag_cover, rag_thick;
	float shear;				/* lean with height, metres per metre */
	float grain;				/* size of the largest billow */
	uint32_t seed;
} sky_t;

/* Extinction at a set of points. foot is the width a pixel covers there. */
static inline void density(const sky_t *s, const vf X, const vf Y, const vf Z, float foot, int most, vf out, vf rag) {
	vf x, y, z, amp, flat, body, billow, wisp;
	const float g = 1.f/s->grain;
	const uint32_t q = s->seed;
	#pragma omp simd
	V {
		float lean = s->shear*(Y[l]-s->base);
		float px = X[l]-lean, pz = Z[l]+.35f*lean, py = Y[l];
		/* Slow turning of the air curls the edges. */
		float a = noise3(px*.0052f,py*.0066f,pz*.0052f,q^11u);
		float b = noise3(px*.0052f+31.4f,py*.0066f,pz*.0052f,q^12u);
		float c = noise3(px*.0052f,py*.0066f,pz*.0052f+17.7f,q^13u);
		x[l] = px+46.f*a; y[l] = py+26.f*b; z[l] = pz+46.f*c;
		float broad = noise3(px*.00091f,.3f,pz*.00091f,q^21u);
		float mid = noise3(px*.0027f,.7f,pz*.0027f,q^22u);
		flat[l] = s->base+s->swell*(broad+.35f*mid)*1.35f;
		amp[l] = noise3(px*.00163f,.5f,pz*.00163f,q^23u)+.55f*noise3(px*.0047f,.1f,pz*.0047f,q^24u);
		body[l] = 0.f; billow[l] = 0.f; wisp[l] = 0.f;
	}
	float f = g, w = 1.f, sum = 0.f;
	for (int o=0; o<most; o++) {
		float size = 1.f/f;
		float keep = smooth(1.6f*foot,3.6f*foot,size);
		if (keep<=0.f) break;
		uint32_t so = q+101u*(uint32_t)o;
		float t = .9f+.37f*o, wk = w*keep;
		#pragma omp simd
		V {
			float n = noise3(x[l]*f+t*7.1f,y[l]*f*1.25f+t*3.3f,z[l]*f-t*5.7f,so);
			body[l] += n*wk;
			billow[l] += (1.f-2.2f*fabsf(n))*wk;
		}
		sum += w; f *= 2.07f; w *= .52f;
	}
	#pragma omp simd
	V {
		float n = body[l]/sum*1.9f;			/* wisps, about -1 to 1 */
		float c = billow[l]/sum;			/* cauliflower, about 0 to 1 */
		float edge = (Y[l]-flat[l]+s->roll*(c-.55f)+s->bite*n)/s->soft;
		float deck = clampf(edge,0.f,1.f);
		deck = deck*deck*(3.f-2.f*deck);
		/* Scud: torn scraps between the hill and the deck. */
		float mid = .5f*(s->rag_low+s->rag_high), half = .5f*(s->rag_high-s->rag_low);
		float h = (Y[l]-mid)/half;
		float patch = s->rag_cover+.62f*amp[l]-.85f*h*h;
		float scrap = clampf((patch+.95f*n+.30f*(c-.6f))*1.35f,0.f,1.f);
		scrap = scrap*scrap*(3.f-2.f*scrap);
		out[l] = s->thick*deck;
		rag[l] = s->rag_thick*scrap*(1.f-deck);
	}
}

static inline float elev(float v) { return 1.5707963f*v*v; }

/* The stretch of a line of sight that can hold cloud. */
static inline void span(const sky_t *s, float e, float *r0, float *r1) {
	float up = fmaxf(sinf(e),1e-4f);
	*r0 = fminf((s->rag_low-34.f)/up,7600.f);
	*r1 = fminf((s->base+s->swell*1.4f+s->soft+130.f)/up,9000.f);
	if (*r1<*r0+60.f) *r1 = *r0+60.f;
}

/* Light in a coarse grid of cells that fan out from the eye.
 * lamps: n of them, each x, y0, y1, z, reach, spread.  out: n+1 values a cell. */
void light_grid(const sky_t *s, const float *lamp, int n, int na, int ne, int nr, float *out, float *held) {
	#pragma omp parallel for schedule(dynamic,2)
	for (int j=0; j<ne; j++) {
		float e = elev((j+.5f)/ne), se = sinf(e), ce = cosf(e), r0, r1;
		span(s,e,&r0,&r1);
		vf x, y, z, d, g, tau, px, py, pz, dx, dy, dz;
		for (int k=0; k<nr; k++) {
			float r = r0+(r1-r0)*(k+.5f)/nr;
			for (int i=0; i<na; i+=LANES) {
				V {
					float a = 6.2831853f*(i+l+.5f)/na-3.1415927f;
					x[l] = sinf(a)*ce*r; y[l] = se*r; z[l] = -cosf(a)*ce*r;
				}
				density(s,x,y,z,9.f,4,d,g);
				V held[(((size_t)j*nr+k)*na+i+l)] = d[l]+g[l];
				for (int m=0; m<=n; m++) {
					V tau[l] = 0.f;
					const float *q = lamp+6*m;
					int steps = m<n ? 13 : 7;
					float t0 = 0.f, reach = m<n ? q[4] : 260.f;
					vf far;
					#pragma omp simd
					V {
						if (m<n) {
							float ty = clampf(y[l],q[1],q[2]);
							dx[l] = q[0]-x[l]; dy[l] = ty-y[l]; dz[l] = q[3]-z[l];
							far[l] = sqrtf(dx[l]*dx[l]+dy[l]*dy[l]+dz[l]*dz[l])+1e-3f;
							dx[l] /= far[l]; dy[l] /= far[l]; dz[l] /= far[l];
						} else {
							dx[l] = .0f; dy[l] = -1.f; dz[l] = 0.f; far[l] = 1e6f;
						}
					}
					for (int t=0; t<steps; t++) {
						float t1 = reach*powf((t+1.f)/steps,1.7f), at = .5f*(t0+t1), len = t1-t0;
						V {
							float h = fminf(at,far[l]);
							px[l] = x[l]+dx[l]*h; py[l] = y[l]+dy[l]*h; pz[l] = z[l]+dz[l]*h;
						}
						density(s,px,py,pz,8.f+.05f*at,4,d,g);
						#pragma omp simd
						V tau[l] += (d[l]+g[l])*clampf(far[l]-t0,0.f,len);
						t0 = t1;
					}
					float *o = out+(((size_t)j*nr+k)*na+i)*(n+1)+m;
					#pragma omp simd
					V {
						/* Each further scattering spreads the light and dulls the shadow. */
						float sum = 0.f, a = 1.f, c = 1.f;
						for (int b=0; b<5; b++) { sum += a*expf(-c*tau[l]); a *= .66f; c *= .38f; }
						float fall = m<n ? powf(q[5]*q[5]/(far[l]*far[l]+q[5]*q[5]),q[5]>1500.f ? 1.f : .78f) : 1.f;
						o[l*(n+1)] = sum*fall*.40f;
					}
				}
			}
		}
	}
}

/* The picture. layers: calm glow, each lamp, clear share of the scud, distance. */
void march(const sky_t *s, int n, int na, int ne, int nr, const float *grid,
		int W, int H, int y0, int y1, int steps, float haze, float *out) {
	const int ch = n+1, C = n+4;
	#pragma omp parallel for schedule(dynamic,4)
	for (int j=y0; j<y1; j++) {
		float e = elev((j+.5f)/H), se = sinf(e), ce = cosf(e), r0, r1;
		span(s,e,&r0,&r1);
		float ds = (r1-r0)/steps, fj = (j+.5f)/H*ne-.5f;
		int j0 = (int)clampf(floorf(fj),0.f,ne-2.f); float wj = clampf(fj-j0,0.f,1.f);
		float pix = 6.2831853f/W;
		vf x, y, z, d, g, T, R, far, sa, ca, off, sum[12];
		int32_t i0[LANES], i1[LANES]; vf wi;
		for (int i=0; i<W; i+=LANES) {
			V {
				float a = 6.2831853f*(i+l+.5f)/W-3.1415927f, fi = (i+l+.5f)/W*na-.5f;
				sa[l] = sinf(a)*ce; ca[l] = -cosf(a)*ce;
				int32_t b = (int32_t)floorf(fi); wi[l] = fi-b;
				i0[l] = (b+na)%na; i1[l] = (b+1)%na;
				off[l] = (float)(mix3(i+l,j,7,s->seed)>>8)/16777216.f;
				T[l] = 1.f; R[l] = 1.f; far[l] = 0.f;
			}
			for (int c=0; c<ch; c++) V sum[c][l] = 0.f;
			for (int k=0; k<steps; k++) {
				float r = r0+ds*(k+.5f);
				V { float q = r+ds*(off[l]-.5f); x[l] = sa[l]*q; y[l] = se*q; z[l] = ca[l]*q; }
				density(s,x,y,z,fmaxf(.75f,r*pix*1.1f),9,d,g);
				float fk = (r-r0)/(r1-r0)*nr-.5f;
				int k0 = (int)clampf(floorf(fk),0.f,nr-2.f); float wk = clampf(fk-k0,0.f,1.f);
				float air = expf(-r/haze), most = 0.f;
				const float *g00 = grid+(((size_t)j0*nr+k0)*na)*ch, *g01 = g00+(size_t)na*ch;
				const float *g10 = g00+(size_t)nr*na*ch, *g11 = g10+(size_t)na*ch;
				vf share;
				#pragma omp simd
				V {
					float hit = 1.f-expf(-(d[l]+g[l])*ds);
					share[l] = T[l]*hit;
					far[l] += share[l]*r;
					R[l] *= expf(-g[l]*ds);
				}
				for (int c=0; c<ch; c++) {
					#pragma omp simd
					V {
						int a = i0[l]*ch+c, b = i1[l]*ch+c;
						float p = lerpf(lerpf(g00[a],g00[b],wi[l]),lerpf(g01[a],g01[b],wi[l]),wk);
						float q = lerpf(lerpf(g10[a],g10[b],wi[l]),lerpf(g11[a],g11[b],wi[l]),wk);
						sum[c][l] += share[l]*lerpf(p,q,wj);
					}
				}
				#pragma omp simd reduction(max:most)
				V { T[l] -= share[l]; most = fmaxf(most,T[l]); }
				(void)air;
				if (most<.004f) break;
			}
			float *o = out+((size_t)(j-y0)*W+i)*C;
			V {
				float full = 1.f/fmaxf(1.f-T[l],.02f);
				for (int c=0; c<ch; c++) o[l*C+c] = sum[c][l]*full;
				o[l*C+ch] = R[l];
				o[l*C+ch+1] = far[l]*full;
				o[l*C+ch+2] = 1.f-T[l];
			}
		}
	}
}

/* Scud seen from the side: optical depth, and the share of it that has light
 * from above. x runs along the hill, y up, and the sheet is deep metres thick. */
void scraps(const sky_t *s, int W, int H, float x0, float x1, float y0, float y1, float deep, int steps, float *out) {
	#pragma omp parallel for schedule(dynamic,4)
	for (int j=0; j<H; j++) {
		float y = y1+(y0-y1)*(j+.5f)/H, pix = (x1-x0)/W;
		for (int i=0; i<W; i+=LANES) {
			vf X, Y, Z, d, g, sum, lit, up;
			V sum[l] = lit[l] = 0.f;
			for (int k=0; k<steps; k++) {
				float z = deep*((k+.5f)/steps-.5f), side = 1.f-4.f*z*z/(deep*deep);
				V { X[l] = x0+(x1-x0)*(i+l+.5f)/W; Y[l] = y; Z[l] = z; }
				density(s,X,Y,Z,pix,7,d,g);
				vf dens;
				V dens[l] = g[l]*side;
				V up[l] = 0.f;
				for (int m=0; m<3; m++) {
					V Y[l] = y+6.f+14.f*m;
					density(s,X,Y,Z,8.f,4,d,g);
					V up[l] += g[l]*(m==0 ? 10.f : 14.f);
				}
				V {
					float a = dens[l]*deep/steps;
					sum[l] += a; lit[l] += a*(.25f+.75f*expf(-.9f*up[l]));
				}
			}
			V {
				if (i+l<W) { out[2*((size_t)j*W+i+l)] = sum[l]; out[2*((size_t)j*W+i+l)+1] = lit[l]; }
			}
		}
	}
}

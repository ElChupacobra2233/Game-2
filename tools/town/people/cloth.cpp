// Wet cloth on a body. Position based with small steps: threads that hardly
// stretch, a fold that costs a little and keeps some of its shape, layers that
// do not pass through each other, and a body of rounded cones that moves from
// one pose to the next while the cloth follows, clings and slips.
//
// The same as tools/storm/figure/cloth.cpp, with boxes besides: seats, mattresses, walls.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>
typedef double R;
struct V { R x, y, z; };
static inline V operator+(V a, V b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline V operator-(V a, V b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static inline V operator*(V a, R s) { return {a.x * s, a.y * s, a.z * s}; }
static inline R dot(V a, V b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V cross(V a, V b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static inline R len(V a) { return std::sqrt(dot(a, a)); }

struct Params {
	R dt; int32_t substeps, frames;
	R gravity, drag, damp, visc;
	R thick, layer;                 // how far layers and the middle of the cloth stay apart from each other and from skin
	R rub, slip;                    // friction between layers and on the body
	R cling, reach;                 // wet cloth is drawn to whatever is nearer than reach
	R yield_, creep;                // folds keep a set
	R vmax;
	R wind_x, wind_y, wind_z;
	R floor_, shrink;               // cones start this much thinner and swell to full size
	int32_t regrid, spare;
};

struct Cone { V a, b; R ra, rb; };
static inline V axis_point(const Cone& c, V p, R& r) {
	V ab = c.b - c.a; R l2 = dot(ab, ab); if (l2 < 1e-12) { r = c.ra; return c.a; }
	R l = std::sqrt(l2), t = dot(p - c.a, ab) / l2; V foot = c.a + ab * t; R away = len(p - foot);
	R k = (c.ra - c.rb) / l; k = std::max(-.95, std::min(.95, k));
	t -= away * k / std::sqrt(1 - k * k) / l; t = std::max(0., std::min(1., t));
	r = c.ra + (c.rb - c.ra) * t; return c.a + ab * t;
}

// Middle, three axes, half sizes, rounding, hold: 17 numbers.
struct Box { V c, u[3]; R h[3], r, hold; };
// How far p is out of the box, and which way is out.
static inline R beside(const Box& b, V p, V& n) {
	V d = p - b.c; R q[3], s[3], m = -1e9; int k = 0; V e{0, 0, 0}; R l2 = 0;
	for (int i = 0; i < 3; i++) { R a = dot(d, b.u[i]); s[i] = a < 0 ? -1. : 1.; q[i] = std::fabs(a) - (b.h[i] - b.r); if (q[i] > m) { m = q[i]; k = i; } if (q[i] > 0) { l2 += q[i] * q[i]; e = e + b.u[i] * (s[i] * q[i]); } }
	if (l2 > 1e-16) { R l = std::sqrt(l2); n = e * (1. / l); return l - b.r; }
	n = b.u[k] * s[k]; return m - b.r;
}

static inline int cell(int a, int b, int c, int M) {
	uint32_t q = (uint32_t)a * 73856093u ^ (uint32_t)b * 19349663u ^ (uint32_t)c * 83492791u; return (int)(q & (M - 1));
}

extern "C" int dress(int nv, R* pos, R* vel, const R* w,
	int ne, const int32_t* edge, const R* rest, const R* comply,
	int nh, const int32_t* hinge, const R* stiff, R* angle,
	int nt, const int32_t* tie, const R* tie_rest,                    // snaps and stitches that only pull
	int nc, const R* cone0, const R* cone1, const R* cone_slip,       // the body at the start and at the end
	int np, const int32_t* pin, const R* pin0, const R* pin1,         // points that are led
	const int32_t* near_start, const int32_t* near_list,
	int nf, const int32_t* face, int nb, const R* box, const Params* P)
{
	std::vector<Box> stuff(nb); std::vector<std::pair<int32_t, int32_t>> lies;
	for (int k = 0; k < nb; k++) { const R* q = box + 17 * k; Box& b = stuff[k]; b.c = {q[0], q[1], q[2]}; for (int i = 0; i < 3; i++) { b.u[i] = {q[3+3*i], q[4+3*i], q[5+3*i]}; b.h[i] = q[12+i]; } b.r = q[15]; b.hold = q[16]; }
	std::vector<V> x(nv), p(nv), v(nv), force(nv), sum(nv); std::vector<R> count(nv);
	for (int i = 0; i < nv; i++) { x[i] = {pos[3*i], pos[3*i+1], pos[3*i+2]}; v[i] = {vel[3*i], vel[3*i+1], vel[3*i+2]}; }
	const int S = P->substeps, M = 1 << 17; const R h = P->dt / S, ih2 = 1. / (h * h), t0 = P->thick, search = t0 + .0045;
	std::vector<std::pair<int32_t, int32_t>> pairs, touch; std::vector<int32_t> head(M), next(nv);
	std::vector<Cone> body(nc), before(nc); const R full = S * P->frames;
	auto at = [&](R t, std::vector<Cone>& out) {
		R grow = 1. - P->shrink * std::max(0., 1. - t * 1.6);
		for (int k = 0; k < nc; k++) { const R *a = cone0 + 8 * k, *b = cone1 + 8 * k; R q[8]; for (int i = 0; i < 8; i++) q[i] = a[i] + (b[i] - a[i]) * t;
			out[k] = {{q[0], q[1], q[2]}, {q[3], q[4], q[5]}, q[6] * grow, q[7] * grow}; } };
	at(0, body);
	int step = 0;
	for (int f = 0; f < P->frames; f++) {
		for (int s = 0; s < S; s++, step++) {
			before = body; at((step + 1) / full, body);
			if (step % P->regrid == 0) {
				std::fill(head.begin(), head.end(), -1); pairs.clear(); touch.clear(); lies.clear();
				for (int i = 0; i < nv; i++) {
					int a = (int)std::floor(x[i].x / search), b = (int)std::floor(x[i].y / search), c = (int)std::floor(x[i].z / search);
					for (int da = -1; da <= 1; da++) for (int db = -1; db <= 1; db++) for (int dc = -1; dc <= 1; dc++)
						for (int j = head[cell(a + da, b + db, c + dc, M)]; j >= 0; j = next[j]) {
							V d = x[i] - x[j]; if (dot(d, d) > search * search) continue;
							bool skip = false; for (int k = near_start[i]; k < near_start[i+1]; k++) if (near_list[k] == j) { skip = true; break; }
							if (!skip) pairs.push_back({i, j}); }
					int k = cell(a, b, c, M); next[i] = head[k]; head[k] = i;
					for (int q = 0; q < nc; q++) { R r; V m = axis_point(body[q], x[i], r); V d = x[i] - m; R lim = r + P->layer + std::max(P->reach, .0) + .012; if (dot(d, d) < lim * lim) touch.push_back({i, q}); }
					for (int q = 0; q < nb; q++) { V n; if (beside(stuff[q], x[i], n) < P->layer + .012) lies.push_back({i, q}); }
				}
				std::sort(pairs.begin(), pairs.end()); pairs.erase(std::unique(pairs.begin(), pairs.end()), pairs.end());
			}
			const R keep = std::max(0., 1. - P->damp * h);
			if (P->drag > 0) {
				std::fill(force.begin(), force.end(), V{0, 0, 0}); const V wind{P->wind_x, P->wind_y, P->wind_z};
				for (int k = 0; k < nf; k++) { int a = face[3*k], b = face[3*k+1], c = face[3*k+2]; V n = cross(x[b] - x[a], x[c] - x[a]); R l = len(n); if (l < 1e-12) continue; n = n * (1. / l);
					V u = (v[a] + v[b] + v[c]) * (1. / 3.) - wind; V g = n * (-dot(n, u) * l * .5 * P->drag / 3.); force[a] = force[a] + g; force[b] = force[b] + g; force[c] = force[c] + g; }
				for (int i = 0; i < nv; i++) v[i] = v[i] + force[i] * std::min(w[i] * h, .4);
			}
			for (int i = 0; i < nv; i++) { p[i] = x[i]; if (w[i] <= 0) continue; v[i] = v[i] * keep; v[i].y -= P->gravity * h; R q = len(v[i]); if (q > P->vmax) v[i] = v[i] * (P->vmax / q); x[i] = x[i] + v[i] * h; }
			const R t = (step + 1) / full;
			for (int k = 0; k < np; k++) x[pin[k]] = V{pin0[3*k], pin0[3*k+1], pin0[3*k+2]} * (1 - t) + V{pin1[3*k], pin1[3*k+1], pin1[3*k+2]} * t;
			for (int q = 0; q < ne; q++) { int k = q, a = edge[2*k], b = edge[2*k+1]; R ws = w[a] + w[b]; if (ws == 0) continue;
				V d = x[a] - x[b]; R l = len(d); if (l < 1e-12) continue; d = d * (-(l - rest[k]) / (l * (ws + comply[k] * ih2))); x[a] = x[a] + d * w[a]; x[b] = x[b] - d * w[b]; }
			for (int k = 0; k < nt; k++) { int a = tie[2*k], b = tie[2*k+1]; R ws = w[a] + w[b]; if (ws == 0) continue; V d = x[a] - x[b]; R l = len(d); if (l <= tie_rest[k] || l < 1e-12) continue;
				R pull = std::min(l - tie_rest[k], .0025); d = d * (-pull / (l * ws)); x[a] = x[a] + d * w[a]; x[b] = x[b] - d * w[b]; }
			for (int k = 0; k < nh; k++) { int i1 = hinge[4*k], i2 = hinge[4*k+1], i3 = hinge[4*k+2], i4 = hinge[4*k+3];
				V e = x[i2] - x[i1]; R el = len(e); if (el < 1e-9) continue; V n1 = cross(x[i1] - x[i3], x[i2] - x[i3]), n2 = cross(x[i2] - x[i4], x[i1] - x[i4]);
				R a1 = dot(n1, n1), a2 = dot(n2, n2); if (a1 < 1e-18 || a2 < 1e-18) continue; R th = std::atan2(dot(cross(n1, n2), e) / el, dot(n1, n2));
				V g3 = n1 * (el / a1), g4 = n2 * (el / a2), g1 = n1 * (dot(x[i3] - x[i2], e) / (el * a1)) + n2 * (dot(x[i4] - x[i2], e) / (el * a2)), g2 = n1 * (-dot(x[i3] - x[i1], e) / (el * a1)) + n2 * (-dot(x[i4] - x[i1], e) / (el * a2));
				R C = th - angle[k]; if (C > M_PI) C -= 2 * M_PI; if (C < -M_PI) C += 2 * M_PI;
				R sq = w[i1] * dot(g1, g1) + w[i2] * dot(g2, g2) + w[i3] * dot(g3, g3) + w[i4] * dot(g4, g4), lam = C / (sq + ih2 / stiff[k]); if (lam != lam) continue;
				R big = .2 / (sq > 0 ? sq : 1.); lam = std::max(-big, std::min(big, lam));
				x[i1] = x[i1] + g1 * (lam * w[i1]); x[i2] = x[i2] + g2 * (lam * w[i2]); x[i3] = x[i3] + g3 * (lam * w[i3]); x[i4] = x[i4] + g4 * (lam * w[i4]); }
			for (size_t k = 0; k < pairs.size(); k++) { int a = pairs[k].first, b = pairs[k].second; R ws = w[a] + w[b]; if (ws == 0) continue; V d = x[a] - x[b]; R l2 = dot(d, d); if (l2 >= t0 * t0 || l2 < 1e-18) continue;
				R l = std::sqrt(l2); V c = d * ((t0 - l) / (l * ws) * .5); x[a] = x[a] + c * w[a]; x[b] = x[b] - c * w[b];
				V rel = (x[a] - p[a]) - (x[b] - p[b]), n = d * (1. / l); rel = (rel - n * dot(rel, n)) * (-P->rub / ws); x[a] = x[a] + rel * w[a]; x[b] = x[b] - rel * w[b]; }
			for (size_t k = 0; k < touch.size(); k++) { int i = touch[k].first, q = touch[k].second; if (w[i] <= 0) continue; R r; V m = axis_point(body[q], x[i], r); V d = x[i] - m; R l = len(d); if (l < 1e-9) continue; V n = d * (1. / l);
				R gap = l - r - P->layer; if (gap >= P->reach) continue; R push = gap < 0 ? -gap : 0.;
				if (gap < 0) x[i] = x[i] + n * std::min(push, .004); else x[i] = x[i] - n * (gap * P->cling);
				// what the body itself has moved at this point
				const Cone &c0 = before[q], &c1 = body[q]; V ab = c1.b - c1.a; R l2 = dot(ab, ab), t1 = l2 > 1e-12 ? std::max(0., std::min(1., dot(m - c1.a, ab) / l2)) : 0.; V was = c0.a + (c0.b - c0.a) * t1;
				V rel = (x[i] - p[i]) - (m - was); rel = rel - n * dot(rel, n); R go = len(rel), hold = P->slip * cone_slip[q] * (push + (gap < P->reach * .5 ? P->cling * .0009 : 0.)); if (go > 1e-12) x[i] = x[i] - rel * std::min(1., hold / go); }
			for (size_t k = 0; k < lies.size(); k++) { int i = lies[k].first; if (w[i] <= 0) continue; const Box& b = stuff[lies[k].second]; V n; R gap = beside(b, x[i], n) - P->layer; if (gap >= 0) continue;
				R push = std::min(-gap, .004); x[i] = x[i] + n * push; V rel = x[i] - p[i]; rel = rel - n * dot(rel, n); R go = len(rel), hold = b.hold * push; if (go > 1e-12) x[i] = x[i] - rel * std::min(1., hold / go); }
			if (P->floor_ > -9) for (int i = 0; i < nv; i++) if (w[i] > 0 && x[i].y < P->floor_) x[i].y = P->floor_;
			for (int i = 0; i < nv; i++) v[i] = (x[i] - p[i]) * (1. / h);
			if (P->visc > 0) { std::fill(sum.begin(), sum.end(), V{0, 0, 0}); std::fill(count.begin(), count.end(), 0.);
				for (int k = 0; k < ne; k++) { int a = edge[2*k], b = edge[2*k+1]; sum[a] = sum[a] + v[b]; sum[b] = sum[b] + v[a]; count[a] += 1; count[b] += 1; }
				for (int i = 0; i < nv; i++) if (w[i] > 0 && count[i] > 0) v[i] = v[i] * (1. - P->visc) + sum[i] * (P->visc / count[i]); }
		}
		if (P->creep > 0) for (int k = 0; k < nh; k++) { int i1 = hinge[4*k], i2 = hinge[4*k+1], i3 = hinge[4*k+2], i4 = hinge[4*k+3]; V e = x[i2] - x[i1]; R el = len(e); if (el < 1e-9) continue;
			V n1 = cross(x[i1] - x[i3], x[i2] - x[i3]), n2 = cross(x[i2] - x[i4], x[i1] - x[i4]); R C = std::atan2(dot(cross(n1, n2), e) / el, dot(n1, n2)) - angle[k]; if (C > M_PI || C < -M_PI) continue;
			if (C > P->yield_) angle[k] += (C - P->yield_) * P->creep; else if (C < -P->yield_) angle[k] += (C + P->yield_) * P->creep; }
	}
	for (int i = 0; i < nv; i++) { pos[3*i] = x[i].x; pos[3*i+1] = x[i].y; pos[3*i+2] = x[i].z; vel[3*i] = v[i].x; vel[3*i+1] = v[i].y; vel[3*i+2] = v[i].z; }
	return (int)pairs.size();
}

// Signed distance to the cones, for whoever wants to know how close the cloth lies.
extern "C" void nearness(int nv, const R* pos, int nc, const R* cone, R* out) {
	for (int i = 0; i < nv; i++) { V p{pos[3*i], pos[3*i+1], pos[3*i+2]}; R best = 1e9;
		for (int k = 0; k < nc; k++) { const R* q = cone + 8 * k; Cone c{{q[0], q[1], q[2]}, {q[3], q[4], q[5]}, q[6], q[7]}; R r; V m = axis_point(c, p, r); best = std::min(best, len(p - m) - r); }
		out[i] = best; }
}

// Edges that pass through a face they do not belong to.
extern "C" int crossing(const R* pos, int ne, const int32_t* edge, int nf, const int32_t* face, R size, uint8_t* hit) {
	auto P = [&](int i) { return V{pos[3*i], pos[3*i+1], pos[3*i+2]}; }; const int M = 1 << 18; std::vector<std::vector<int32_t>> grid(M); auto fl = [&](R a) { return (int)std::floor(a / size); };
	for (int f = 0; f < nf; f++) { V a = P(face[3*f]), b = P(face[3*f+1]), c = P(face[3*f+2]);
		for (int i = fl(std::min({a.x, b.x, c.x})); i <= fl(std::max({a.x, b.x, c.x})); i++) for (int j = fl(std::min({a.y, b.y, c.y})); j <= fl(std::max({a.y, b.y, c.y})); j++) for (int k = fl(std::min({a.z, b.z, c.z})); k <= fl(std::max({a.z, b.z, c.z})); k++) grid[cell(i, j, k, M)].push_back(f); }
	int n = 0;
	for (int e = 0; e < ne; e++) { int i = edge[2*e], j = edge[2*e+1]; V a = P(i), b = P(j), d = b - a; hit[e] = 0;
		for (int q = fl(std::min(a.x, b.x)); q <= fl(std::max(a.x, b.x)) && !hit[e]; q++) for (int r = fl(std::min(a.y, b.y)); r <= fl(std::max(a.y, b.y)) && !hit[e]; r++) for (int s = fl(std::min(a.z, b.z)); s <= fl(std::max(a.z, b.z)) && !hit[e]; s++)
			for (int f : grid[cell(q, r, s, M)]) { int u = face[3*f], v = face[3*f+1], w = face[3*f+2]; if (u == i || v == i || w == i || u == j || v == j || w == j) continue;
				V A = P(u), e1 = P(v) - A, e2 = P(w) - A, h = cross(d, e2); R det = dot(e1, h); if (std::fabs(det) < 1e-16) continue; V t = a - A; R uu = dot(t, h) / det; if (uu < 0 || uu > 1) continue;
				V qq = cross(t, e1); R vv = dot(d, qq) / det; if (vv < 0 || uu + vv > 1) continue; R tt = dot(e2, qq) / det; if (tt > 0 && tt < 1) { hit[e] = 1; n++; break; } } }
	return n;
}

// Fill triangles of a flat picture with values that run evenly between their corners.
extern "C" void paint(int nt, const R* xy, const R* val, int k, int W, int H, R* out, uint8_t* hit) {
	for (int t = 0; t < nt; t++) {
		const R* p = xy + 6 * t; const R* v = val + 3 * k * t;
		R d = (p[2] - p[0]) * (p[5] - p[1]) - (p[4] - p[0]) * (p[3] - p[1]);
		if (std::fabs(d) < 1e-12) continue;
		int x0 = std::max(0, (int)std::floor(std::min({p[0], p[2], p[4]}) - 1)), x1 = std::min(W - 1, (int)std::ceil(std::max({p[0], p[2], p[4]}) + 1));
		int y0 = std::max(0, (int)std::floor(std::min({p[1], p[3], p[5]}) - 1)), y1 = std::min(H - 1, (int)std::ceil(std::max({p[1], p[3], p[5]}) + 1));
		for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) {
			R qx = x + .5, qy = y + .5;
			R b = ((qx - p[0]) * (p[5] - p[1]) - (p[4] - p[0]) * (qy - p[1])) / d, c = ((p[2] - p[0]) * (qy - p[1]) - (qx - p[0]) * (p[3] - p[1])) / d, a = 1 - b - c;
			if (a < -1e-9 || b < -1e-9 || c < -1e-9) continue;
			R* o = out + (size_t)(y * W + x) * k;
			for (int i = 0; i < k; i++) o[i] = a * v[i] + b * v[k + i] + c * v[2 * k + i];
			hit[y * W + x] = 1;
		}
	}
}

// membw THREADS: speed of reading 2 GiB of memory with the processor, GB/s, best and median of 7. gcc -O3 -march=native -pthread membw.c -o membw
#include <immintrin.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
static char *buf; static size_t size = 2UL << 30; static int nt; static volatile long long sink[256]; // volatile: otherwise GCC drops the whole read loop as dead code
static double now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec * 1e-9; }
static void *work(void *p) {
    long id = (long)p; size_t part = size / nt & ~255UL; __m256i *a = (__m256i *)(buf + id * part), s = _mm256_setzero_si256(), u = s, v = s, w = s;
    for (size_t i = 0; i + 4 <= part / 32; i += 4) {
        s = _mm256_xor_si256(s, _mm256_load_si256(a + i)); u = _mm256_xor_si256(u, _mm256_load_si256(a + i + 1));
        v = _mm256_xor_si256(v, _mm256_load_si256(a + i + 2)); w = _mm256_xor_si256(w, _mm256_load_si256(a + i + 3));
    }
    sink[id * 8 % 256] = _mm256_extract_epi64(_mm256_xor_si256(_mm256_xor_si256(s, u), _mm256_xor_si256(v, w)), 0); return 0;
}
static int cmp(const void *a, const void *b) { double d = *(double *)a - *(double *)b; return d < 0 ? -1 : d > 0; }
int main(int c, char **v) {
    nt = c > 1 ? atoi(v[1]) : 1; if (nt < 1 || nt > 32) return 1;
    buf = aligned_alloc(4096, size); if (!buf) return 1; memset(buf, 1, size);
    double r[7]; pthread_t t[32];
    for (int k = 0; k < 7; k++) { double b = now(); for (long i = 0; i < nt; i++) pthread_create(t + i, 0, work, (void *)i); for (int i = 0; i < nt; i++) pthread_join(t[i], 0); r[k] = size / (now() - b) / 1e9; }
    qsort(r, 7, sizeof *r, cmp); printf("%2d threads: median %.1f GB/s, best %.1f\n", nt, r[3], r[6]); return 0;
}

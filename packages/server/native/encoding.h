/* HTTP content-coding selection. Codec availability is supplied by the native
 * adapter. No request bytes or Goose slices are retained here. */
#ifndef GANDR_ENCODING_H
#define GANDR_ENCODING_H
#include <stddef.h>
#include <string.h>
#include <strings.h>

typedef struct { int q[4], wildcard, present; unsigned seen; } GandrEncoding;
static void gandr_encoding_init(GandrEncoding *p) {
    *p = (GandrEncoding){ .q = {1000, 0, 0, 0}, .wildcard = -1 };
}
static int gandr_encoding_token(unsigned char c) {
    return (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
        (c >= '0' && c <= '9') || (c != 0 && strchr("!#$%&'*+-.^_`|~", c) != NULL);
}
static void gandr_encoding_space(const char *s, size_t n, size_t *i) {
    while (*i < n && (s[*i] == ' ' || s[*i] == '\t')) ++*i;
}
/* Repeated fields are combined. For conflicting duplicate codings use the
 * lowest weight, so a later entry cannot undo an explicit exclusion. */
static int gandr_encoding_add(GandrEncoding *p, const char *s, size_t n) {
    size_t i = 0; p->present = 1;
    while (i < n) {
        gandr_encoding_space(s, n, &i);
        if (i == n) break;
        if (s[i] == ',') { ++i; continue; }
        size_t start = i;
        while (i < n && gandr_encoding_token((unsigned char)s[i])) ++i;
        if (start == i) return 0;
        size_t length = i - start;
        int coding = length == 8 && !strncasecmp(s + start, "identity", 8) ? 0 :
            length == 4 && !strncasecmp(s + start, "gzip", 4) ? 1 :
            length == 2 && !strncasecmp(s + start, "br", 2) ? 2 :
            length == 7 && !strncasecmp(s + start, "deflate", 7) ? 3 :
            length == 1 && s[start] == '*' ? 4 : -1;
        int q = 1000;
        gandr_encoding_space(s, n, &i);
        if (i < n && s[i] == ';') {
            ++i; gandr_encoding_space(s, n, &i);
            if (i == n || (s[i] != 'q' && s[i] != 'Q')) return 0;
            ++i; gandr_encoding_space(s, n, &i);
            if (i == n || s[i++] != '=') return 0;
            gandr_encoding_space(s, n, &i);
            if (i == n || (s[i] != '0' && s[i] != '1')) return 0;
            int whole = s[i++] - '0'; q = whole * 1000;
            if (i < n && s[i] == '.') {
                ++i; int place = 100, digits = 0;
                while (i < n && s[i] >= '0' && s[i] <= '9') {
                    int d = s[i++] - '0';
                    if (++digits > 3 || (whole && d != 0)) return 0;
                    q += d * place; place /= 10;
                }
            }
            gandr_encoding_space(s, n, &i);
        }
        if (i < n && s[i] != ',') return 0;
        if (coding >= 0) {
            if (coding == 4) {
                if (p->wildcard < 0 || q < p->wildcard) p->wildcard = q;
            } else {
                if (!(p->seen & (1u << coding)) || q < p->q[coding]) p->q[coding] = q;
                p->seen |= 1u << coding;
            }
        }
        if (i < n) ++i;
    }
    return 1;
}
static void gandr_encoding_finish(GandrEncoding *p) {
    if (p->wildcard >= 0) {
        for (int coding = 1; coding < 4; ++coding)
            if (!(p->seen & (1u << coding))) p->q[coding] = p->wildcard;
        if (p->wildcard == 0 && !(p->seen & 1)) p->q[0] = 0;
    }
}
/* Preserve identity when no field was supplied. Prefer br then gzip over
 * identity on equal positive weights. Unavailable codings cannot be selected. */
static int gandr_encoding_select(const GandrEncoding *p, int eligible, int gzip, int br) {
    int selected = p->q[0] > 0 ? 0 : -1;
    int best = p->q[0];
    if (eligible && p->present) {
        if (gzip && p->q[3] > 0 && p->q[3] >= best) { selected = 3; best = p->q[3]; }
        if (gzip && p->q[1] > 0 && p->q[1] >= best) { selected = 1; best = p->q[1]; }
        if (br && p->q[2] > 0 && p->q[2] >= best) selected = 2;
    }
    return selected;
}
#endif

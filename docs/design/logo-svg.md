# Logo SVG replica review

Toby requested a faithful SVG replica of the supplied `website/public/logo.png`,
using actual image comparison rather than a visual guess. A dedicated subagent
implemented `tools/trace_logo.py` and produced `website/public/logo.svg` without
embedding a raster. The original PNG and live website references are unchanged.

The selected trace uses 37,634 colored/alpha vector shapes from a 627px working
image with 1024-color quantization. The shapes preserve the pose, silhouette,
eye/bill detail, lettering, orange accents and soft shading. Main-agent review
found visible horizontal antialias seams in an earlier candidate. Extending the
scanline coverage fixed the striping; the final 520px light/dark comparison sheet
was inspected again and has smooth fills.

This remains a high-fidelity approximation, not an exact or compact hand-drawn
vector master. Quantization/rasterization and edge/shading differences remain.
The SVG is 3,989,634 bytes versus the PNG's 682,094 bytes, so this pass does not
justify switching the live website asset. Compact contour traces were tested
(383–18,651 paths, approximately 119KB–2.2MB) and retained in build/logo-svg;
they lost more shading/detail than the selected trace.

Final direct-render ImageMagick/Inkscape comparison at 520px: RMSE 1221.79 on
the 16-bit scale, PSNR 34.41dB. Light/dark composite RMSE is 2258.87/1130.64.
Native 1254px RMSE is 1706.43. Metrics depend on rasterizer/resampling and must
be considered together with the actual side-by-side images; low errors from
resizing an already-rendered native image alone masked the earlier stripe bug.

Review artifacts: `build/logo-svg/comparison-sheet-520.png`, `REPORT.txt` and
`MANIFEST.json`. The manifest records SHA256 and byte sizes for the original,
selected SVG, helper, final native render and comparison sheet. Earlier trace
attempts and contour candidates are retained. B090 stays partial: the SVG
replica artifact is ready for review; production asset choice, a compact master
and final brand/mascot decisions remain open.

Immutable review packet: [sources and comparison evidence](../../results/batches/logo-svg-20261212T044129Z/manifest.json).

## Compact base-layer study

At Toby's request, a separate `website/public/logo-layers.svg` explores the
black outline/silhouette, one dark-orange bill fill and one flat light-gray
head/neck fill. The helper `tools/trace_logo_layers.py` extracts connected
semantic masks from the original PNG and fits smooth contours using an isolated
VTracer installation. It does not embed a raster. Three paint groups use four
fitted paths, instead of tens of thousands of colored scanline rectangles.

Main-agent image review found and corrected a clipped upper bill, an artificial
vertical neck edge, disconnected orange echoes and dark shading left behind as
black tufts. The current study deliberately crops the lower neck before the
wordmark and omits lettering, wheels, eye and shading. It demonstrates the
compactness of simple layers; it is not a complete faithful logo replacement.
The detailed SVG and original PNG are unchanged, and the website still uses PNG.
See `build/logo-layers/REPORT.txt`, its 520px preview/comparison and the current
review packet for exact sizes, reproduction checks and comparison limitations.

The reviewed study is 8,632 bytes, or 4,374 bytes in a deterministic gzip-9 stream without filename metadata (the `.gz` file is 4,390 bytes). Independently rasterized group/mask overlaps are 0.948338 silhouette, 0.996259 gray and 0.861772 bill IoU; these validate contour fitting/stroke expansion against the extracted masks, not complete original-logo likeness. Earlier agent overlap values were a measurement error and are explicitly superseded in `build/logo-layers/REPORT.txt`. The final helper reproduces the same SVG bytes.

## First band-limited darker gray — December 12

The separate `website/public/logo-layers-gray.svg` retains the exact base groups
and adds one source-derived medium-gray group (`#c1bdbf`), with five fitted paths.
It has four paint groups/nine paths total: 14,810 bytes raw, 7,212 deterministic
gzip-9 bytes. The incremental cost is 6,178 raw / 2,838 gzip bytes over the
8,632 / 4,374-byte base. `tools/trace_logo_shaded.py` reproduces it byte-for-byte;
it uses the original PNG and connected base mask, without modifying old assets.

Main review rejected an earlier x=850 shading crop that made a vertical edge,
a shade that skipped the next medium gray, and stale baseline size figures.
The corrected shade follows the full connected head/neck area and retains the
deliberate y<850 study crop. The original, base and new 520px comparison was
inspected. Source-derived-mask versus isolated-group alpha IoU is 0.932584;
this measures fitted shading contour overlap, not full-logo likeness.

Current evidence is `build/logo-layers-gray/{metadata.json,REPORT.txt,
comparison-520.png,dark-mask-overlay.png}` and
`build/error-design-review/logo-verification.json`. Original PNG, detailed SVG,
base SVG and base tracing helper hashes are unchanged. The live site still
uses the original PNG. Further eye, lettering, extra orange or gray layers and
any production asset switch remain unselected under partial B090.

## Cumulative light-to-dark paint — December 12 correction

Toby clarified the intended construction: each shade covers its own regions
**and all darker neutral regions**. Later darker layers overpaint those areas.
Do not carve a separate brightness band for each gray. This gives the earlier
layers larger, more continuous areas; it does not guarantee every intermediate
SVG will be smaller, because additional dark detail may enter its mask.

The current `logo-layers-gray.svg` uses cumulative neutral brightness <=205,
without the former lower bound of150. The fill stays #c1bdbf. The original,
base and band-limited variant are preserved, including
`website/public/logo-layers-gray-banded.svg` and
`build/logo-layers-gray/banded-before-cumulative`. Existing cropped goose-fill
and color masks still keep this within the head/neck and preserve the bill.

Binary trace holes now use a compound even-odd path. Previously converting
white hole contours to gray incorrectly covered lighter islands, exposed by
an overlap drop; the correction keeps them unpainted. Current shade: one SVG
path with seven contours; four paint groups/five paths overall. Current delivery:
17,821 bytes raw /7,704 deterministic gzip-9 bytes. This is an intermediate
cumulative layer, not a finished monochrome eye/detail treatment.

Comparison: `build/logo-layers-gray/comparison-cumulative-520.png`. Focused
checks verify the cumulative mask contains every old band pixel plus additional
darker pixels, preserves all original/base/older SVG hashes and reproduces
byte-for-byte. Contour-mask IoU is recorded in
`build/logo-cumulative-review/checks.json`; it measures fitting fidelity, not
complete-logo likeness. No website/runtime behavior changed; live PNG remains.

## Existing raster-to-SVG tools — December 12

Toby requested existing projects/services rather than inventing tracing from
scratch. Our source PNG is raster; converting it to actual SVG paths is tracing
or vectorization. Primary references checked:

- [VTracer project](https://github.com/visioncortex/vtracer) and
  [browser demo](https://www.visioncortex.org/vtracer/): color tracing, curve
  fitting and a stacking strategy. The project explicitly describes stacked
  shapes as a way to avoid complicated holes. This is already the tracing
  engine called by our helpers; our code selects masks/palette/layers.
- [Potrace](https://potrace.sourceforge.net/): smooth silhouette tracing with SVG
  output from bitmap input. Useful for independently tracing cumulative gray
  masks; its standard tracing model is bitmap foreground/background.
- [Inkscape Trace Bitmap guide](https://inkscape-manuals.readthedocs.io/en/latest/tracing-an-image.html):
  interactive brightness cutoff/color tracing and multiple stacked scans.
- [ImageTracerJS](https://github.com/jankovicsandras/imagetracerjs): open source
  JavaScript raster vectorizer with browser and Node examples.

For the current logo, compare VTracer's direct color/stacking options and
Potrace on the cumulative masks before writing another tracing algorithm. Tool
existence does not guarantee exact shading or a smaller final SVG. This research
does not authorize uploading the original to an external service or adding more
logo layers; the next active task is B052 runtime development.

## Clean mascot reconstruction — December 19

The renewed goal is a mascot without the lower wordmark and ornaments, with a
smooth, intentional lower-neck contour. Removing the text pixels alone cannot
recover artwork that the lettering obscures; cropping at the lettering also
creates an uneven silhouette. Keep the original PNG and previous vector studies.

Recommended sequence: repair only the obscured lower region in a separate raster
candidate, retaining the face, beak, eye and upper silhouette. Review its
transparent outline on both light and dark backgrounds, then vectorize the
approved shape using a few layered fills. Compare the untouched upper region
against the original independently of the deliberately reconstructed lower
region. A whole-image similarity score would penalize the intended removal and
cannot alone establish quality. No new raster or SVG was generated in this
renewed design discussion, and the production asset has not been replaced.

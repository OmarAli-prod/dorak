# Regenerates lib/ui/glyphs.dart from design/icons/{24,16}/*.svg. Run from the project root.
import glob, os

out = ["// GENERATED from design/icons/*.svg by design/icons/gen_dart.py (see ICONS.md). Do not edit by hand.",
       "// ignore_for_file: constant_identifier_names", ""]
names = []
for size in ("24", "16"):
    for f in sorted(glob.glob(f"design/icons/{size}/*.svg")):
        parts = os.path.basename(f)[:-4].split("-")
        ident = parts[0] + "".join(x.capitalize() for x in parts[1:])
        out.append(f"const _{ident} = '{open(f).read().strip()}';")
        names.append((ident, size))
out += ["", "/// Dorak's drawn icon set. Each value is one SVG; color comes from currentColor.", "enum DorakGlyph {"]
for i, (n, s) in enumerate(names):
    out.append(f"  {n}(_{n}, {s}){',' if i < len(names) - 1 else ';'}")
out += ["", "  const DorakGlyph(this.svg, this.designSize);", "  final String svg;", "  final double designSize;", "}"]
open("lib/ui/glyphs.dart", "w").write("\n".join(out) + "\n")
print(len(names), "glyphs")

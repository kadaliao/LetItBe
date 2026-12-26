"""把 App 里的泥（LumpShader.metal）转成官网用的 WebGL2 着色器。

    python3 ios/Tools/port_shader.py

两边是同一坨泥，改了长相就重新跑一遍，不要手改 web/shader.js。
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
source = (ROOT / "ios/LetItBeApp/Lump/LumpShader.metal").read_text()

uniforms = re.search(r"struct LumpUniforms \{(.*?)\};", source, re.S).group(1)
body = source[source.index("// MARK: - 距离场工具"):]

# 片元入口换成 GLSL 的写法，坐标系翻成左上角为原点，输出从线性转回 sRGB
body = re.sub(
    r"fragment float4 lumpFragment\(.*?\{\n\s*float2 pixel = in\.position\.xy;",
    "out vec4 fragColor;\n\nvec4 lump() {\n    float2 pixel = float2(gl_FragCoord.x, u.resolution.y - gl_FragCoord.y);",
    body, flags=re.S,
)
body = re.sub(r",\s*constant LumpUniforms &u", "", body)
body = re.sub(r"\(constant LumpUniforms &u\)", "()", body)
body = re.sub(r",\s*u\)", ")", body)
body = body.replace("formOf(u)", "formOf()")
body = body.replace("static ", "").replace("atan2(", "atan(")

glsl = [f"uniform {kind} u_{name};" for kind, name in re.findall(r"(\w+) (\w+);", uniforms)]
text = "\n".join(glsl) + "\n\n" + body + """

vec3 encode(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

void main() {
    vec4 c = lump();
    fragColor = vec4(encode(c.rgb), 1.0);
}
"""
text = re.sub(r"\bu\.", "u_", text)
text = re.sub(r"\bfloat([234])\b", r"vec\1", text)
text = re.sub(r"^\s*//.*\n", "", text, flags=re.M)

assert "constant" not in text and "[[" not in text and "&" not in text.replace("&&", ""), "有没转干净的 Metal 语法"
(ROOT / "web/shader.js").write_text(
    "// 由 ios/Tools/port_shader.py 从 LumpShader.metal 生成，不要手改。\n"
    f"export const fragmentSource = `#version 300 es\nprecision highp float;\nprecision highp int;\n{text}`;\n"
)
print("web/shader.js", len(text), "chars")

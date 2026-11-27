// Ghostty premultiplies translucent pixels in linear light, but the compositor blends in sRGB,
// so light backgrounds come out far too bright. Re-premultiply in sRGB instead.
vec3 enc(vec3 c) { return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }
vec3 dec(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 c = texture(iChannel0, fragCoord / iResolution.xy);
    if (c.a > 0.0 && c.a < 1.0) c.rgb = dec(c.a * enc(c.rgb / c.a));
    fragColor = c;
}

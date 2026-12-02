import Foundation

public enum WashShader {
    public static func surfaceModifier(isGlass: Bool, isMatteOrTire: Bool) -> String {
        let glassFlag = isGlass ? "1.0" : "0.0"
        let matteFlag = isMatteOrTire ? "1.0" : "0.0"
        return """
        uniform sampler2D washMaskTex;
        uniform sampler2D polishMaskTex;

        float pw_hash31(vec3 p) {
            p = fract(p * vec3(0.1031, 0.1030, 0.0973));
            p += dot(p, p.yxz + 33.33);
            return fract((p.x + p.y) * p.z);
        }

        float pw_noise(vec3 p) {
            vec3 i = floor(p);
            vec3 f = fract(p);
            vec3 u = f * f * (3.0 - 2.0 * f);
            float a = mix(mix(pw_hash31(i), pw_hash31(i + vec3(1.0, 0.0, 0.0)), u.x),
                          mix(pw_hash31(i + vec3(0.0, 1.0, 0.0)), pw_hash31(i + vec3(1.0, 1.0, 0.0)), u.x), u.y);
            float b = mix(mix(pw_hash31(i + vec3(0.0, 0.0, 1.0)), pw_hash31(i + vec3(1.0, 0.0, 1.0)), u.x),
                          mix(pw_hash31(i + vec3(0.0, 1.0, 1.0)), pw_hash31(i + vec3(1.0, 1.0, 1.0)), u.x), u.y);
            return mix(a, b, u.z);
        }

        #pragma body
        vec4 wm = texture2D(washMaskTex, _surface.diffuseTexcoord);
        vec4 pm = texture2D(polishMaskTex, _surface.diffuseTexcoord);

        float mud = wm.r;
        float film = wm.g;
        float foam = wm.b;
        float wet = wm.a;
        float wax = pm.r;
        float radar = pm.g;

        vec3 baseCol = _surface.diffuse.rgb;
        float rough = _surface.roughness;
        float metal = _surface.metalness;
        vec3 localP = (u_inverseModelViewTransform * vec4(_surface.position, 1.0)).xyz;

        // 1. Ceramic wax polish deepens clearcoat reflection
        if (wax > 0.01 && \(matteFlag) < 0.5) {
            rough = mix(rough, 0.04, wax * 0.85);
            metal = mix(metal, min(0.85, metal + 0.18), wax);
            baseCol *= (1.0 + wax * 0.05);
        }

        // 2. Water droplets & glass mist haze
        if (wet > 0.01) {
            vec3 dropCell = localP * 48.0;
            float dRnd = pw_hash31(floor(dropCell));
            float drop = smoothstep(0.45, 0.16, length(fract(dropCell) - 0.5)) * step(0.42, dRnd);
            if (\(glassFlag) > 0.5) {
                baseCol = mix(baseCol, vec3(0.68, 0.80, 0.88), wet * 0.42 + drop * 0.25);
                rough = mix(rough, 0.34, wet * 0.55);
            } else {
                rough = mix(rough, 0.045, wet * 0.82);
                baseCol += vec3(0.08, 0.11, 0.14) * drop * wet;
            }
        }

        // 3. Stubborn traffic film haze
        if (film > 0.01) {
            vec3 hazeCol = vec3(0.44, 0.41, 0.36);
            baseCol = mix(baseCol, hazeCol, film * (\(glassFlag) > 0.5 ? 0.52 : 0.40));
            rough = mix(rough, 0.78, film * 0.75);
            metal *= (1.0 - film * 0.75);
        }

        // 4. Chunky organic 3D mud
        if (mud > 0.01) {
            float mGrain = pw_noise(localP * 34.0) * 0.6 + pw_noise(localP * 90.0) * 0.4;
            vec3 mudCol = mix(vec3(0.20, 0.14, 0.085), vec3(0.40, 0.29, 0.18), mGrain);
            // 薄い所は土ぼこり、濃い所は乾いた泥
            float cover = smoothstep(0.08, 0.85, mud + (mGrain - 0.5) * 0.35);
            baseCol = mix(baseCol, mudCol, clamp(cover * 0.94, 0.0, 0.94) * smoothstep(0.0, 0.12, mud));
            rough = mix(rough, 0.95, mud);
            metal *= (1.0 - mud);
        }

        // 5. Isotropic 3D bubbly snow foam locked in car local space
        if (foam > 0.01) {
            vec3 pos = localP;
            vec3 warp = vec3(sin(pos.y * 8.5 + pos.z * 6.5), sin(pos.z * 8.1 + pos.x * 6.2), sin(pos.x * 8.8 + pos.y * 7.1)) * 0.30;
            vec3 cell = pos * 26.0 + warp;
            vec3 cid = floor(cell);
            float rnd = pw_hash31(cid);
            vec3 jitter = vec3(rnd - 0.5, fract(rnd * 17.3) - 0.5, fract(rnd * 31.7) - 0.5) * 0.52;
            float bDist = length(fract(cell) - 0.5 - jitter);
            float rad = 0.25 + 0.28 * fract(rnd * 11.1);
            float bubble = smoothstep(rad + 0.14, rad * 0.35, bDist) * (0.58 + 0.42 * rnd);
            float foamAmt = clamp(foam * (0.60 + 0.48 * bubble), 0.0, 0.95);
            if (\(matteFlag) > 0.5) { foamAmt *= 0.70; }
            vec3 foamCol = mix(vec3(0.84, 0.92, 0.98), vec3(1.0, 1.0, 1.0), bubble);
            baseCol = mix(baseCol, foamCol, foamAmt);
            rough = mix(rough, 0.30, foamAmt);
            metal *= (1.0 - foamAmt);
        }

        // 6. Glass dirt/foam opacity boost so dirty glass looks dusty/covered until squeegeed
        if (\(glassFlag) > 0.5) {
            float cover = clamp(max(mud, max(foam, film * 0.65)), 0.0, 1.0);
            _surface.diffuse.a = mix(_surface.diffuse.a, 0.98, cover);
        }

        // 7. Dirt Scan Radar glow highlight
        if (radar > 0.01) {
            _surface.emission.rgb += vec3(0.14, 0.92, 0.95) * radar * 0.85;
        }

        _surface.diffuse.rgb = baseCol;
        _surface.roughness = clamp(rough, 0.03, 0.98);
        _surface.metalness = clamp(metal, 0.0, 0.96);
        """
    }
}

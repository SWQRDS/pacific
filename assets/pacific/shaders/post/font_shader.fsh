#version 330
#extension GL_ARB_separate_shader_objects : require

layout(std140) uniform FontShaderUbo {
    vec4 Color1;
    vec4 Color2;
    float time;
    float speed;
    int mode;
    float _pad0;     // ВАЖНО: Добавляем 4 байта для выравнивания vec4 bounds
    vec4 bounds;     // x, y, width, height (физические пиксели)
    vec2 screenRes;  // физическое разрешение (width, height)
    float stripesScale;
    float rainbowSpeed;
} config;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;
uniform sampler2D Sampler0;

void main() {
    vec2 screenPos = texCoord * 2.0 - 1.0; // NDC (-1 to 1); screenquad only gives texCoord
    // Переводим координаты из NDC в физические пиксели (0..Width, 0..Height)
    // В Minecraft 1.21.2 Y=1.0 - верх, Y=-1.0 - низ.
    vec2 pixelPos = vec2(
    (screenPos.x + 1.0) * 0.5 * config.screenRes.x,
    (1.0 - screenPos.y) * 0.5 * config.screenRes.y
    );

    // Проверка границ. Если данные в UBO верны, discard не даст закрасить фон.
    if (pixelPos.x < config.bounds.x || pixelPos.x > config.bounds.x + config.bounds.z ||
    pixelPos.y < config.bounds.y || pixelPos.y > config.bounds.y + config.bounds.w) {
        discard;
    }

    // UV координаты внутри сегмента (0..1)
    vec2 uv = (pixelPos - config.bounds.xy) / config.bounds.zw;
    vec4 texColor = texture(Sampler0, uv);

    if (texColor.a < 0.02) discard;

    // Твой эффект полосок/градиента
    float factor = fract((pixelPos.y / 100.0) * config.stripesScale + config.time * config.rainbowSpeed);
    float smoothFactor = abs(factor * 2.0 - 1.0);

    vec4 finalColor = (config.mode == 0) ? mix(config.Color1, config.Color2, smoothFactor) : config.Color1;
    fragColor = vec4(finalColor.rgb, texColor.a * finalColor.a);
}
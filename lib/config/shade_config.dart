/// 建筑阴影场景配置，与原 Web 版 `src/config/shadeConfig.js` 语义一致。
class ShadeConfig {
  const ShadeConfig({
    required this.scenarios,
    required this.defaultScenario,
    required this.layerLabel,
    required this.scenarioLabel,
  });

  final List<String> scenarios;
  final String defaultScenario;
  final String layerLabel;
  final String scenarioLabel;
}

const shadeConfig = ShadeConfig(
  scenarios: ['09:00', '12:00', '15:00'],
  defaultScenario: '12:00',
  layerLabel: '建物による推定日陰',
  scenarioLabel: '日陰条件',
);

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

/// 地图交互回归测试：验证滚轮缩放可以放大也可以缩小，
/// 防止配置（flags / cameraConstraint / min-maxZoom）把缩放锁死。
void main() {
  testWidgets('滚轮向下缩小、向上放大（当前交互配置）', (WidgetTester tester) async {
    final controller = MapController();
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 500,
          height: 700,
          child: FlutterMap(
            mapController: controller,
            options: MapOptions(
              initialCenter: const LatLng(35.683, 139.7575),
              initialZoom: 14.2,
              minZoom: 12,
              maxZoom: 17,
              // 与 App 相同的 containCenter 约束，验证其不阻止缩小。
              cameraConstraint: CameraConstraint.containCenter(
                bounds: LatLngBounds(
                  const LatLng(35.672, 139.744),
                  const LatLng(35.694, 139.771),
                ),
              ),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.drag |
                    InteractiveFlag.pinchZoom |
                    InteractiveFlag.pinchMove |
                    InteractiveFlag.scrollWheelZoom |
                    InteractiveFlag.doubleTapZoom |
                    InteractiveFlag.flingAnimation,
              ),
            ),
            children: const [],
          ),
        ),
      ),
    );
    await tester.pump();

    final startZoom = controller.camera.zoom;

    // 滚轮向下（dy > 0）→ 缩小
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: const Offset(250, 350),
        scrollDelta: const Offset(0, 200),
      ),
    );
    await tester.pump();
    final zoomOut = controller.camera.zoom;
    expect(zoomOut, lessThan(startZoom), reason: '滚轮向下应该缩小，实际 zoom=$zoomOut');

    // 滚轮向上（dy < 0）→ 放大
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: const Offset(250, 350),
        scrollDelta: const Offset(0, -200),
      ),
    );
    await tester.pump();
    final zoomIn = controller.camera.zoom;
    expect(zoomIn, greaterThan(zoomOut), reason: '滚轮向上应该放大，实际 zoom=$zoomIn');
  });
}

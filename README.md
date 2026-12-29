# LiDAR Studio 3D

Нативное iOS-приложение для локального LiDAR-сканирования. SwiftUI + ARKit + SceneKit.

## Возможности MVP
- ARKit world tracking и mesh reconstruction на LiDAR-совместимых iPhone.
- Накопление feature points в мировых координатах.
- Экспорт point cloud в ASCII PLY.
- Экспорт реконструированной поверхности в OBJ.
- Русская и английская локализации.
- Локальная обработка без облачного сервера.

## Сборка
Откройте `LiDARStudio3D.xcodeproj` в Xcode, укажите собственный Bundle Identifier и Team, затем соберите на iPhone с LiDAR.

Для сборки без Mac используйте GitHub Actions workflow `Build unsigned iOS IPA`. Он собирает неподписанный IPA на macOS runner. Затем скачайте artifact и подпишите/установите его через Sideloadly на Windows.

## Ограничения
Это MVP, не метрологический сканер. Точность LiDAR зависит от условий и дальности. Облако feature points не равно плотному фотограмметрическому облаку; OBJ mesh создаётся из ARKit scene reconstruction. Текстурирование камеры, ICP/loop closure, фотограмметрия, измерения и дополнительные экспорты запланированы на следующие версии.

Не используйте результат для критичных измерений без независимой калибровки и проверки.

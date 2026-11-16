import 'package:flutter/material.dart';

import '../theme.dart';

/// 카카오 지도 키가 없을 때 보여주는 간이 한반도 지도.
class KoreaMapPainter extends CustomPainter {
  /// 그릴 때의 모드. 모드가 바뀌면 다시 그립니다.
  final bool dark = AppColors.dark;

  /// 위도·경도를 이 간이 지도 위의 위치로 대략 변환합니다.
  ///
  /// 그려진 육지 모양에 맞춘 근사치라 실제 지도처럼 정확하지는 않습니다.
  static Offset project(double latitude, double longitude, Size size) {
    const minLongitude = 126.0;
    const maxLatitude = 38.6;
    final x = .22 + (longitude - minLongitude) / 3.6 * .46;
    final y = .04 + (maxLatitude - latitude) / 5.4 * .9;
    return Offset(x * size.width, y * size.height);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()..color = AppColors.mapWater;
    canvas.drawRect(Offset.zero & size, background);

    final water = Paint()..color = AppColors.mapWater;
    final coast = Path()
      ..moveTo(size.width * .62, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * .67, size.height)
      ..cubicTo(
        size.width * .76,
        size.height * .85,
        size.width * .62,
        size.height * .76,
        size.width * .7,
        size.height * .62,
      )
      ..cubicTo(
        size.width * .78,
        size.height * .45,
        size.width * .62,
        size.height * .36,
        size.width * .7,
        size.height * .2,
      )
      ..close();
    canvas.drawPath(coast, water);

    final land = Paint()..color = AppColors.mapLand;
    final outline = Paint()
      ..color = AppColors.mapLandEdge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final korea = Path()
      ..moveTo(size.width * .48, size.height * .04)
      ..cubicTo(
        size.width * .38,
        size.height * .08,
        size.width * .35,
        size.height * .16,
        size.width * .42,
        size.height * .23,
      )
      ..cubicTo(
        size.width * .28,
        size.height * .24,
        size.width * .25,
        size.height * .36,
        size.width * .33,
        size.height * .44,
      )
      ..cubicTo(
        size.width * .24,
        size.height * .52,
        size.width * .23,
        size.height * .65,
        size.width * .31,
        size.height * .72,
      )
      ..cubicTo(
        size.width * .26,
        size.height * .8,
        size.width * .3,
        size.height * .92,
        size.width * .41,
        size.height * .97,
      )
      ..cubicTo(
        size.width * .52,
        size.height * .9,
        size.width * .57,
        size.height * .8,
        size.width * .55,
        size.height * .7,
      )
      ..cubicTo(
        size.width * .7,
        size.height * .57,
        size.width * .59,
        size.height * .45,
        size.width * .62,
        size.height * .33,
      )
      ..cubicTo(
        size.width * .57,
        size.height * .2,
        size.width * .55,
        size.height * .11,
        size.width * .48,
        size.height * .04,
      )
      ..close();
    canvas.drawPath(korea, land);
    canvas.drawPath(korea, outline);

    final road = Paint()
      ..color = AppColors.divider
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (var i = 0; i < 7; i++) {
      final path = Path()
        ..moveTo(size.width * (.28 + i * .045), size.height * .1)
        ..cubicTo(
          size.width * (.18 + i * .07),
          size.height * .35,
          size.width * (.6 - i * .025),
          size.height * .55,
          size.width * (.3 + i * .05),
          size.height * .95,
        );
      canvas.drawPath(path, road);
    }
    for (var i = 0; i < 5; i++) {
      final path = Path()
        ..moveTo(size.width * .25, size.height * (.2 + i * .14))
        ..cubicTo(
          size.width * .38,
          size.height * (.1 + i * .18),
          size.width * .56,
          size.height * (.36 + i * .1),
          size.width * .65,
          size.height * (.24 + i * .13),
        );
      canvas.drawPath(path, road);
    }

    final smallRoad = Paint()
      ..color = AppColors.surfaceSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8;
    for (var i = 0; i < 12; i++) {
      canvas.drawLine(
        Offset(size.width * .29, size.height * (.12 + i * .07)),
        Offset(size.width * .59, size.height * (.08 + i * .07)),
        smallRoad,
      );
    }

    final labelStyle = TextStyle(
      color: AppColors.textSubtle,
      fontSize: 11,
      fontWeight: FontWeight.w600,
    );
    _paintLabel(
      canvas,
      '강원특별자치도',
      Offset(size.width * .47, size.height * .15),
      labelStyle,
    );
    _paintLabel(
      canvas,
      '충청북도',
      Offset(size.width * .33, size.height * .48),
      labelStyle,
    );
    _paintLabel(
      canvas,
      '전라남도',
      Offset(size.width * .37, size.height * .82),
      labelStyle,
    );
  }

  void _paintLabel(Canvas canvas, String text, Offset offset, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant KoreaMapPainter oldDelegate) =>
      oldDelegate.dark != dark;
}

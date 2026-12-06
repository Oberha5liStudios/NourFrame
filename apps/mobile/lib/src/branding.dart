import 'package:material_ui/material_ui.dart';

const tambleGreen = Color(0xff266f39);

class BrandMark extends StatelessWidget {
  const BrandMark({this.height = 27, super.key});
  final double height;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: 1,
    child: Image.asset(
      'assets/brand/tamble-lockup.png',
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'Tamble',
      filterQuality: FilterQuality.medium,
    ),
  );
}

class BrandProfileHeader extends StatelessWidget {
  const BrandProfileHeader({required this.onProfile, super.key});
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(child: BrandMark()),
      IconButton(
        tooltip: 'Account',
        onPressed: onProfile,
        icon: const CircleAvatar(
          radius: 15,
          backgroundColor: Color(0xffe4f3e9),
          child: Icon(Icons.person_outline, color: tambleGreen, size: 20),
        ),
      ),
    ],
  );
}

class SunriseBowl extends StatelessWidget {
  const SunriseBowl({required this.size, super.key});
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/brand/sunrise-bowl.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
    filterQuality: FilterQuality.medium,
  );
}

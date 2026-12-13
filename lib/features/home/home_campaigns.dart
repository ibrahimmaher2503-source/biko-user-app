part of 'home_view.dart';

class _Campaigns extends StatefulWidget {
  const _Campaigns({required this.onBook});
  final VoidCallback onBook;
  @override
  State<_Campaigns> createState() => _CampaignsState();
}

class _CampaignsState extends State<_Campaigns> {
  int page = 0;
  void _guide() => showBikoBottomSheet<void>(
    context: context,
    builder: (context) => SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'التوصيل مع بيكو',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const ListTile(
              leading: Icon(Icons.route_rounded),
              title: Text('حدد نقطة الاستلام والوجهة'),
            ),
            const ListTile(
              leading: Icon(Icons.inventory_2_outlined),
              title: Text('اكتب بيانات الطرد وراجع السعر'),
            ),
            const ListTile(
              leading: Icon(Icons.forum_outlined),
              title: Text('اختر عرض السائق وتابع طلبك'),
            ),
            PrimaryButton(
              label: 'ابدأ الطلب',
              onPressed: () {
                Navigator.of(context).pop();
                widget.onBook();
              },
            ),
          ],
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(20) / 20;
    return Column(
      children: [
        SizedBox(
          height: scale <= 1.1 ? 160 : 160 * scale + 50,
          child: PageView(
            onPageChanged: (value) => setState(() => page = value),
            children: [
              for (final photo in [true, false])
                Semantics(
                  button: true,
                  child: GestureDetector(
                    onTap: photo ? widget.onBook : _guide,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: UserColors.text),
                          if (photo) ...[
                            Image.asset(
                              'assets/biko/courier.webp',
                              fit: BoxFit.cover,
                              alignment: const Alignment(-.65, 0),
                              excludeFromSemantics: true,
                            ),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    Color(0xE611243B),
                                    UserColors.text,
                                  ],
                                  stops: [.31, .61, 1],
                                ),
                              ),
                            ),
                          ] else
                            const Align(
                              alignment: Alignment(-.77, 0),
                              child: JourneyMark(icon: Icons.route_rounded),
                            ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FractionallySizedBox(
                              widthFactor: scale > 1.25 ? 0.72 : 0.55,
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  start: 16,
                                  end: 4,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      photo
                                          ? 'طردك يوصل\nمع بيكو'
                                          : 'أول طلب ليك؟',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            height: 1.4,
                                          ),
                                    ),
                                    const SizedBox(height: 12),
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 7,
                                        ),
                                        child: Text(
                                          photo ? 'اطلب توصيل' : 'شوف الخطوات',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (int i = 0; i < 2; i++)
              Container(
                width: page == i ? 20 : 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: page == i ? UserColors.primary : UserColors.border,
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

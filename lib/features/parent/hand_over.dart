import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/said.dart';
import '../../data/providers.dart';
import 'parent_card.dart';

/// «سلّم الهاتف لطفلك»: يبقى «براق» وحده على الشاشة، فلا يخرج منه الطفل إلى غيره،
/// حتى يستعيد ولي الأمر هاتفه من هنا، أو كما يقول له الهاتف حين يسأله.
class HandOver extends ConsumerStatefulWidget {
  const HandOver({super.key});

  @override
  ConsumerState<HandOver> createState() => _HandOverState();
}

class _HandOverState extends ConsumerState<HandOver> {
  /// طُلب من الهاتف، وصاحبه لم يوافق بعد.
  bool _asked = false;

  Future<void> _ask(Future<void> Function() what, String refused) async {
    final page = ScaffoldMessenger.of(context);
    try {
      await what();
    } on PlatformException {
      say(page, refused);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(aloneOnScreenProvider, (_, now) {
      if (!_asked || now.valueOrNull != true) return;
      final children = ref.read(childrenProvider).valueOrNull ?? const [];
      context.go(children.length > 1 ? '/who' : '/home');
    });
    final alone = ref.watch(aloneOnScreenProvider).valueOrNull ?? false;
    final children = ref.watch(childrenProvider).valueOrNull ?? const [];
    // لا طفل بعد يُسلَّم إليه.
    if (children.isEmpty && !alone) return const SizedBox.shrink();
    final phone = ref.watch(screenPinProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ParentCard(
        child: alone
            ? ListTile(
                key: const Key('take_back'),
                leading: const Icon(Icons.screen_lock_portrait),
                title: const Text('استعِد الهاتف من طفلك'),
                subtitle: const Text(
                    '«براق» وحده على الشاشة الآن، فلا يخرج منه طفلك إلى غيره'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    _ask(phone.unpin, 'استعده من الهاتف نفسه، كما ثبّتَّه'),
              )
            : ListTile(
                key: const Key('hand_over'),
                leading: const Icon(Icons.screen_lock_portrait_outlined),
                title: const Text('سلّم الهاتف لطفلك'),
                subtitle: const Text(
                    'يبقى «براق» وحده على الشاشة حتى تستعيده من هنا برمزك، '
                    'ولو لترد على مكالمة. يسألك الهاتف أولًا، فوافق'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  _asked = true;
                  _ask(phone.pin, 'لم يقبل الهاتف الآن، حاول مرة أخرى');
                },
              ),
      ),
    );
  }
}

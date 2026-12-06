import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'services/auth_service.dart';
import 'account/native_sign_in.dart';
import 'account/privacy.dart';
import 'account/device_lock.dart';
import 'auto_sync.dart';
import 'services/mobile_authorization.dart';
import 'account/screen.dart';
import 'wellness/routine.dart';
import 'wellness/sync.dart';
import 'wellness/walk.dart';
import 'wellness/walk_screen.dart';
import 'wellness/trends.dart';
import 'health/screen.dart';
import 'health/data.dart';
import 'health/controller.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'database/app_database.dart';
import 'providers.dart';
export 'providers.dart' show sessionProvider, databaseProvider;
import 'nutrition/screen.dart';
import 'planner/screen.dart';
import 'progress/screen.dart';
import 'services/notification_service.dart';


final _router = GoRouter(
  initialLocation: NotificationService.instance.launchRoute ?? '/today',
  routes: [
    GoRoute(path:'/account',builder:(_,_)=>const AccountPage()),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppScaffold(shell: shell),
      branches: [
        _tab('/today', (_, _) => const TodayScreen()),
        _tab('/nutrition', (_, _) => const NutritionScreen()),
        _tab('/planner', (context, state) => PlannerScreen(
          onProfile: (ref) => _showSettings(context, ref),
          mealId: state.uri.queryParameters['meal'],
          action: state.uri.queryParameters['action'],
          showReminders: state.uri.queryParameters['settings'] == 'reminders',
          expectedRevision: int.tryParse(state.uri.queryParameters['revision'] ?? ''),
          key: ValueKey(state.uri.queryParameters['tap']),
        )),
        _tab('/progress', (context, _) => ProgressScreen(onProfile: (ref) => _showSettings(context, ref))),
        _tab('/health', (context, state) => HealthScreen(
          key: ValueKey(state.uri.queryParameters['tap']),
          openRoutine: state.uri.queryParameters['section'] == 'routine',
          onProfile: (ref) => _showSettings(context, ref, showConnections: true),
        ), routes: [
          GoRoute(path: 'connections', builder: (_, _) => const ConnectionsPage()),
          GoRoute(path: 'walks', redirect: (_, _) => '/walks'),
          GoRoute(path: 'routine', redirect: (_, _) => '/health?section=routine&tap=${DateTime.now().microsecondsSinceEpoch}'),
          GoRoute(path: 'trends', builder: (_, _) => const ActivityTrends()),
        ]),
        _tab('/walks', (_, _) => const WalkPage()),
      ],
    ),
  ],
);

StatefulShellBranch _tab(String path, GoRouterWidgetBuilder builder, {List<RouteBase> routes = const []}) {
  return StatefulShellBranch(initialLocation: path, routes: [
    GoRoute(
      path: path,
      routes: routes,
      // A fresh root page also discards its scroll storage and any pushed detail screens.
      pageBuilder: (context, state) => NoTransitionPage<void>(
        key: ValueKey((path, state.extra)),
        child: Builder(builder: (pageContext) => builder(pageContext, state)),
      ),
    ),
  ]);
}

class HealthOsApp extends StatelessWidget {
  const HealthOsApp({super.key});

  @override
  Widget build(BuildContext context) {
    NotificationService.instance.onRoute=(path)=>_router.go(path);
    const seed = Color(0xFF28854B);
    return MaterialApp.router(
      title: 'Tamble',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.light,
      theme: _theme(seed),
      routerConfig: _router,
      builder: (context, child) => AuthGate(child: child ?? const SizedBox.shrink()),
    );
  }

  ThemeData _theme(Color seed) {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF5F7F9),
      cardTheme: CardThemeData(elevation: 0, color:Colors.white,
        shape: RoundedRectangleBorder(side:BorderSide(color:scheme.outlineVariant.withValues(alpha:.35)),borderRadius: BorderRadius.circular(16))),
      navigationBarTheme: NavigationBarThemeData(height: 70, indicatorShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
      inputDecorationTheme: InputDecorationTheme(filled: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
    );
  }
}

class AuthGate extends ConsumerWidget {
  const AuthGate({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if(session.isLoading)return const Material(color:Colors.white,child:Center(child:CircularProgressIndicator(color:Color(0xff28854b))));
    if(session.value!=null){ref.watch(foregroundSyncProvider);ref.watch(foregroundHealthProvider);ref.watch(recorderProvider);}
    return session.when(
      loading: () => const Material(color: Colors.white, child: Center(child: CircularProgressIndicator(color: Color(0xff28854b)))),
      error: (error, _) => LoginScreen(error: error.toString()),
      data: (value) {
        if (value == null) return const LoginScreen();
        if (Platform.isAndroid && !AuthService.developmentBypass) {
          return DeviceLockGate(authService: ref.read(authServiceProvider), onSignOut: () => _signOut(ref), child: child);
        }
        return child;
      },
    );
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({this.error, super.key});
  final String? error;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with WidgetsBindingObserver {
  final navigator = GlobalKey<NavigatorState>();
  @override
  void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); }
  @override
  void dispose() { WidgetsBinding.instance.removeObserver(this); super.dispose(); }
  @override
  Future<bool> didPopRoute() async {
    if (navigator.currentState?.canPop() == true) { navigator.currentState!.pop(); return true; }
    return false;
  }
  late final Future<bool> savedFingerprint = Platform.isAndroid
      ? ref.read(authServiceProvider).hasBiometricSignIn()
      : Future.value(false);
  bool signingIn = false;
  String? error;

  @override
  Widget build(BuildContext context) {
    return Navigator(key:navigator, pages:[MaterialPage(child:_welcome())],
      onDidRemovePage: (_) {});
  }

  Widget _welcome() {
    final message = widget.error ?? error;
    return Material(
      color: Colors.white,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              const Icon(Icons.spa_rounded, color: Color(0xFF28854B), size: 52),
              const SizedBox(height: 20),
              Text('Tamble', style: Theme.of(context).textTheme.displaySmall?.copyWith(color: const Color(0xff17261e), fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              Text('Your nutrition, plans, and progress — private, connected, and available offline.', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: const Color(0xff53655a), height: 1.4)),
              const Spacer(),
              if (message != null) ...[
                Text(message, style: const TextStyle(color: Color(0xffa6302a))),
                const SizedBox(height: 12),
              ],
              FutureBuilder<bool>(
                future: savedFingerprint,
                builder: (context, snapshot) => snapshot.data == true
                    ? OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        onPressed: signingIn ? null : () => _signIn(fingerprint: true),
                        icon: const Icon(Icons.fingerprint),
                        label: const Text('Sign in with fingerprint'),
                      )
                    : const SizedBox.shrink(),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF267949), foregroundColor: Colors.white, minimumSize: const Size.fromHeight(56)),
                onPressed: signingIn ? null : _signIn,
                icon: signingIn ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.lock_open_rounded),
                label: const Text('Sign in securely'),
              ),
              Center(child:TextButton(onPressed:()=>navigator.currentState!.push(MaterialPageRoute<void>(
                builder:(_)=>const PrivacyPage())),child:const Text('Privacy policy'))),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _signIn({bool fingerprint = false}) async {
    setState(() {
      signingIn = true;
      error = null;
    });
    try {
      final auth = ref.read(authServiceProvider);
      if (fingerprint) {
        await auth.signInWithFingerprint();
        if (mounted) ref.invalidate(sessionProvider);
        return;
      }
      final account = await auth.signIn(
        inApp: _openNativeSignIn,
      );
      if (mounted && account != null) ref.invalidate(sessionProvider);
    } catch (_) {
      if (mounted) setState(() => error = fingerprint ? 'Fingerprint sign-in did not finish. Try again or sign in with your password.' : 'Sign-in did not finish. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          signingIn = false;
        });
      }
    }
  }

  Future<String?> _openNativeSignIn(MobileAuthorization request) =>
      navigator.currentState!.push<String>(MaterialPageRoute(builder: (ctx) =>
        NativeSignIn(transaction:request,onDone:(code)=>Navigator.pop(ctx,code))));

}

class AppScaffold extends ConsumerStatefulWidget {
  const AppScaffold({required this.shell, super.key});
  final StatefulNavigationShell shell;

  @override
  ConsumerState<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends ConsumerState<AppScaffold> {
  int tabVisit = 0;

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final recorder=ref.watch(recorderProvider);
    return Scaffold(
      body: Column(children:[Expanded(child:shell),ListenableBuilder(listenable:recorder,builder:(ctx,_){
        if(!recorder.hasWalk || GoRouterState.of(context).uri.path=='/walks')return const SizedBox.shrink();
        return Material(color:const Color(0xffe2f2e7),child:ListTile(dense:true,leading:const Icon(Icons.directions_walk),title:Text(recorder.running?'Walk recording':'Walk paused'),trailing:const Icon(Icons.chevron_right),onTap:()=>ctx.go('/walks')));
      })]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (index) => context.go(shell.route.branches[index].initialLocation!, extra: ++tabVisit),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today_rounded), label: 'Today'),
          NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant_rounded), label: 'Nutrition'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month_rounded), label: 'Planner'),
          NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights_rounded), label: 'Progress'),
          NavigationDestination(icon: Icon(Icons.favorite_outline), selectedIcon: Icon(Icons.favorite_rounded), label: 'Health'),
          NavigationDestination(icon: Icon(Icons.directions_walk_outlined), selectedIcon: Icon(Icons.directions_walk_rounded), label: 'Walks'),
        ],
      ),
    );
  }
}

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meals = ref.watch(todayMealsProvider);
    final manual = ref.watch(latestWeightProvider).value;
    final rows=ref.watch(healthRowsProvider).value??[], cache=ref.watch(healthSettingsProvider).value?['training']??{};
    final weight=combinedWeights([?manual],rows,cache).lastOrNull;
    final today=dateKey(DateTime.now()),steps=ActivityDays(rows).values[today]?['steps'];
    final training=sessions(rows,cache,gps:ref.watch(wellnessHistoryProvider).gps).where((w)=>dateKey(at(w.start))==today);
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => _sync(ref),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
              sliver: SliverList.list(children: [
                _Header(onProfile: () => _showSettings(context, ref)),
                const SizedBox(height: 24),
                DaySummary(day:DateUtils.dateOnly(DateTime.now())),
                Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:()=>context.go('/nutrition'),icon:const Icon(Icons.add),label:const Text('Log food'))),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: _MetricCard(icon: Icons.monitor_weight_outlined, label: 'Weight', value: weight == null ? '—' : '${(weight.kilograms * 2.2046226218).toStringAsFixed(1)} lb', subtitle: weight == null ? 'Add a weigh-in' : DateFormat.MMMd().format(weight.measuredAt.toLocal()))),
                  const SizedBox(width: 12),
                  Expanded(child: InkWell(onTap:()=>context.go('/health'),child:_MetricCard(icon: Icons.directions_walk_rounded, label: 'Steps', value: metricValue('steps',steps), subtitle: steps==null?'Open Health':'Device activity'))),
                ]),
                const SizedBox(height: 24),
                Text('Today’s meals', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                meals.when(
                  loading: () => const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator())),
                  error: (error, _) => _EmptyState(icon: Icons.cloud_off_rounded, title: 'Showing cached data', message: 'Sync is unavailable. Pull down when the server is reachable.\n$error'),
                  data: (items) => items.isEmpty
                      ? const _EmptyState(icon: Icons.calendar_today_rounded, title: 'No meals scheduled', message: 'Published meals for today appear here.')
                      : Column(children: [for (final meal in items) Padding(padding: const EdgeInsets.only(bottom: 12), child: _MealCard(meal: meal))]),
                ),
                const SizedBox(height: 20),
                for(final w in training)ListTile(leading:const Icon(Icons.fitness_center),title:Text(w.title),subtitle:Text('${(w.durationMs/60000).round()} min · ${w.source}'),onTap:()=>context.go('/health')),
                const TodayRoutine(),
                FilledButton.tonalIcon(onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => _QuickWeighInDialog(onSave: ref.read(databaseProvider).logWeight),
                ), icon: const Icon(Icons.add_rounded), label: const Text('Quick weigh-in')),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sync(WidgetRef ref) async {
    final session = await ref.read(sessionProvider.future);
    if (session == null) return;
    final now = DateTime.now();
    try {
    await ref.read(nutritionSyncProvider)(now);
    } catch (_) { /* Local entries remain available while the server is offline. */ }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onProfile});
  final VoidCallback onProfile;
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const BrandMark(),
          Text(DateFormat('EEEE, MMMM d').format(DateTime.now()), style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary)),
          const SizedBox(height: 4),
          Text('Today', style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900)),
        ])),
        IconButton.filledTonal(onPressed: onProfile, icon: const Icon(Icons.person_outline_rounded)),
      ]);
}


class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.icon, required this.label, required this.value, required this.subtitle});
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: Theme.of(context).colorScheme.primary), const SizedBox(height: 16), Text(label, style: Theme.of(context).textTheme.labelMedium), const SizedBox(height: 3), Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)), Text(subtitle, style: Theme.of(context).textTheme.bodySmall)])));
}

class _MealCard extends ConsumerWidget {
  const _MealCard({required this.meal});
  final LocalPlannedMeal meal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consumed = meal.status == 'consumed';
    final nutrients = jsonDecode(meal.nutrientsJson) as Map<String, dynamic>;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(width: 52, padding: const EdgeInsets.symmetric(vertical: 10), decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(16)), child: Column(children: [Text(DateFormat.jm().format(meal.scheduledAt.toLocal()), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11))])),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(meal.category.replaceAll('_', ' ').toUpperCase(), style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.primary, letterSpacing: .8)),
            const SizedBox(height: 3),
            Text(meal.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(meal.portionDescription, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 10),
            Text([if (nutrients['caloriesKcal'] != null) '${(nutrients['caloriesKcal'] as num).round()} kcal', if (nutrients['proteinGrams'] != null) '${(nutrients['proteinGrams'] as num).round()} g protein'].join(' · '), style: Theme.of(context).textTheme.labelMedium),
          ])),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: consumed ? 'Consumed' : 'Mark as eaten',
            onPressed: consumed ? null : () async {
              await ref.read(databaseProvider).consumeMeal(meal);
              await NotificationService.instance.cancelMeal(meal.id);
            },
            icon: Icon(consumed ? Icons.check_circle_rounded : Icons.check_rounded),
          ),
        ]),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(30), child: Center(child: Column(children: [Icon(icon, size: 38, color: Theme.of(context).colorScheme.primary), const SizedBox(height: 12), Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)), const SizedBox(height: 6), Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall)]))));
}

class FeatureScreen extends StatelessWidget {
  const FeatureScreen({required this.title, required this.icon, required this.message, super.key});
  final String title;
  final IconData icon;
  final String message;
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w900)),
            const Spacer(),
            Center(child: Column(children: [
              Icon(icon, size: 54, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              SizedBox(width: 280, child: Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge)),
            ])),
            const Spacer(),
          ]),
        ),
      );
}

class _QuickWeighInDialog extends StatefulWidget {
  const _QuickWeighInDialog({required this.onSave});
  final Future<void> Function(double kilograms) onSave;

  @override
  State<_QuickWeighInDialog> createState() => _QuickWeighInDialogState();
}

class _QuickWeighInDialogState extends State<_QuickWeighInDialog> {
  String input = '';
  String? error;
  bool saving = false;

  Future<void> save() async {
    if (saving) return;
    final pounds = double.tryParse(input.trim());
    if (pounds == null || !pounds.isFinite || pounds < 44 || pounds > 1543) {
      setState(() => error = 'Enter a weight between 44 and 1543 lb.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.onSave(pounds / 2.2046226218);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Couldn’t save your weight. Try again.';
        });
      }
      return;
    }
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AlertDialog(
      title: const Text('Quick weigh-in'),
      content: TextField(
        autofocus: true,
        readOnly: saving,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: 'Weight', suffixText: 'lb', errorText: error),
        onChanged: (value) => input = value,
        onSubmitted: (_) => save(),
      ),
      actions: [
        TextButton(onPressed: saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: saving ? null : save, child: const Text('Save')),
      ],
    ),
  );
}

void _showSettings(BuildContext context, WidgetRef ref, {bool showConnections = false}) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Profile', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          if (showConnections)
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Connections & privacy'),
              onTap: () {
                Navigator.pop(context);
                _router.push('/health/connections');
              },
            ),
          ListTile(leading: const Icon(Icons.notifications_outlined), title: const Text('Meal reminders'), subtitle: const Text('Scheduled locally after plan sync'), onTap: (){Navigator.pop(context);_router.go('/planner?settings=reminders&tap=${DateTime.now().microsecondsSinceEpoch}');}),
          ListTile(leading: const Icon(Icons.privacy_tip_outlined), title:const Text('Account & privacy'), onTap:(){Navigator.pop(context);_router.push('/account');}),
          ListTile(leading: const Icon(Icons.logout_rounded), title: const Text('Sign out'), onTap: () async {
            await _signOut(ref);
            if (context.mounted) Navigator.pop(context);
          }),
        ]),
      ),
    ),
  );
}

Future<void> _signOut(WidgetRef ref) async {
  await ref.read(recorderProvider).pause();
  try {
    await ref.read(planPushProvider).unregister();
  } catch (_) {
    // The local session can still be cleared while offline.
  }
  await NotificationService.instance.clear();
  await ref.read(authServiceProvider).signOut(keepFingerprint: Platform.isAndroid);
  ref.invalidate(sessionProvider);
}

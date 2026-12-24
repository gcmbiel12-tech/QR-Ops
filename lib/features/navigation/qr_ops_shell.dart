import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/qr_auth_gateway.dart';
import '../../domain/qr_record_repository.dart';
import '../../domain/qr_ops_plan.dart';
import '../../data/qr_sync_service.dart';
import '../../data/qr_plan_entitlement_service.dart';
import '../auth/qr_account_page.dart';
import '../auth/qr_new_password_dialog.dart';
import '../auth/qr_sync_notice_card.dart';
import '../home/home_page.dart';
import '../qr_create/qr_create_page.dart';
import '../qr_create/qr_creation_service.dart';
import '../qr_scan/qr_scan_page.dart';
import '../qr_scan/qr_ocr_page.dart';
import '../qr_history/qr_organize_page.dart';

class _Area {
  const _Area({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class QrOpsShell extends StatefulWidget {
  const QrOpsShell({
    super.key,
    required this.repository,
    this.authGateway,
    this.syncService,
    this.planEntitlementService,
    this.themeMode = ThemeMode.light,
    this.onThemeModeChanged,
  });

  final QrRecordRepository repository;
  final QrAuthGateway? authGateway;
  final QrSyncService? syncService;
  final QrPlanEntitlementService? planEntitlementService;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;

  @override
  State<QrOpsShell> createState() => _QrOpsShellState();
}

class _QrOpsShellState extends State<QrOpsShell>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  static const _areas = [
    _Area(
      label: 'Início',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _Area(
      label: 'Criar',
      icon: Icons.qr_code_2_outlined,
      selectedIcon: Icons.qr_code_2_rounded,
    ),
    _Area(
      label: 'Ler',
      icon: Icons.qr_code_scanner_outlined,
      selectedIcon: Icons.qr_code_scanner_rounded,
    ),
    _Area(
      label: 'Escanear',
      icon: Icons.document_scanner_outlined,
      selectedIcon: Icons.document_scanner,
    ),
    _Area(
      label: 'Organizar',
      icon: Icons.folder_open_outlined,
      selectedIcon: Icons.folder_rounded,
    ),
  ];

  int _selectedIndex = 0;

  /// Brings each area in softly when the user changes to it.
  late final _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  late final _entranceCurve = CurvedAnimation(
    parent: _entrance,
    curve: Curves.easeOutCubic,
  );
  int _historyRefreshToken = 0;
  QrStyleRequest? _styleRequest;
  final Set<int> _visitedAreas = {0};
  late final QrCreationService _creationService;
  QrOpsPlanCapabilities _capabilities = QrOpsPlans.free;
  late final ValueNotifier<QrOpsPlanCapabilities> _capabilitiesNotifier =
      ValueNotifier(_capabilities);
  StreamSubscription<QrAuthUser?>? _planAuthSubscription;
  StreamSubscription<QrPasswordRecoveryEvent>? _recoverySubscription;
  String? _userId;
  Timer? _planRefreshTimer;
  int _planLoadGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _creationService = QrCreationService(widget.repository);
    _userId = widget.authGateway?.currentUser?.id;
    _planAuthSubscription = widget.authGateway?.authStateChanges.listen((user) {
      _onUserChanged(user?.id);
      _loadCapabilities(user?.id);
    }, onError: (Object _) {});
    _recoverySubscription = widget.authGateway?.passwordRecoveryEvents.listen(
      _onPasswordRecovery,
    );
    widget.syncService?.changes.addListener(_refreshRecords);
    _loadCapabilities(widget.authGateway?.currentUser?.id);
    if (widget.authGateway != null && widget.planEntitlementService != null) {
      _planRefreshTimer = Timer.periodic(const Duration(minutes: 5), (_) {
        final userId = widget.authGateway?.currentUser?.id;
        if (userId != null) _loadCapabilities(userId, resetToFree: false);
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final userId = widget.authGateway?.currentUser?.id;
    if (userId != null) _loadCapabilities(userId, resetToFree: false);
  }

  /// Each account sees only its own records, so lists must reload with it.
  void _onUserChanged(String? userId) {
    if (!mounted || userId == _userId) return;
    setState(() {
      _userId = userId;
      _historyRefreshToken++;
    });
  }

  void _refreshRecords() {
    if (mounted) setState(() => _historyRefreshToken++);
  }

  void _onPasswordRecovery(QrPasswordRecoveryEvent event) {
    // The event can arrive before the first frame, when opened from the link.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final auth = widget.authGateway;
      if (!mounted || auth == null) return;
      final messenger = ScaffoldMessenger.of(context);
      if (event == QrPasswordRecoveryEvent.linkRejected) {
        messenger.showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 10),
            content: Text(
              'Este link expirou ou foi aberto em outro navegador. Peça um novo e abra-o no mesmo aparelho e navegador em que pediu.',
            ),
          ),
        );
        return;
      }
      final changed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => QrNewPasswordDialog(auth: auth),
      );
      if (changed == true) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Senha alterada com sucesso.')),
        );
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _loadCapabilities(
    String? userId, {
    bool resetToFree = true,
  }) async {
    final generation = ++_planLoadGeneration;
    // Never carry the previous account entitlement into a new account session.
    if (resetToFree && mounted) {
      _setCapabilities(QrOpsPlans.free);
    }
    if (userId == null || widget.planEntitlementService == null) {
      if (mounted) _setCapabilities(QrOpsPlans.free);
      return;
    }
    try {
      final capabilities = await widget.planEntitlementService!
          .loadCapabilities(userId);
      if (!mounted || generation != _planLoadGeneration) return;
      if (widget.authGateway?.currentUser?.id != userId) return;
      _setCapabilities(capabilities);
    } on Object {
      if (!mounted || generation != _planLoadGeneration) return;
      if (widget.authGateway?.currentUser?.id != userId) return;
      _setCapabilities(QrOpsPlans.free);
    }
  }

  void _setCapabilities(QrOpsPlanCapabilities capabilities) {
    if (!mounted) return;
    setState(() => _capabilities = capabilities);
    _capabilitiesNotifier.value = capabilities;
  }

  @override
  void dispose() {
    _planLoadGeneration++;
    _entranceCurve.dispose();
    _entrance.dispose();
    _capabilitiesNotifier.dispose();
    WidgetsBinding.instance.removeObserver(this);
    _planRefreshTimer?.cancel();
    _planAuthSubscription?.cancel();
    _recoverySubscription?.cancel();
    widget.syncService?.changes.removeListener(_refreshRecords);
    super.dispose();
  }

  void _selectArea(int index) {
    if (index != _selectedIndex && !MediaQuery.disableAnimationsOf(context)) {
      _entrance.forward(from: 0);
    }
    setState(() {
      _selectedIndex = index;
      _visitedAreas.add(index);
    });
  }

  Future<void> _openAccount() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => QrAccountPage(
          auth: widget.authGateway,
          syncService: widget.syncService,
          repository: widget.repository,
          capabilities: _capabilities,
          capabilitiesListenable: _capabilitiesNotifier,
          themeMode: widget.themeMode,
          onThemeModeChanged: widget.onThemeModeChanged,
        ),
      ),
    );
    // A backup may have been restored there.
    _refreshRecords();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= 720;

        return Scaffold(
          body: Row(
            children: [
              if (useRail)
                SafeArea(
                  child: NavigationRail(
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: _selectArea,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (final area in _areas) _railDestination(area),
                    ],
                  ),
                ),
              Expanded(
                child: FadeTransition(
                  opacity: _entranceCurve,
                  child: SlideTransition(
                    position: Tween(
                      begin: const Offset(0, .02),
                      end: Offset.zero,
                    ).animate(_entranceCurve),
                    child: IndexedStack(
                      index: _selectedIndex,
                      children: [
                        if (_visitedAreas.contains(0))
                          HomePage(
                            onNavigate: _selectArea,
                            onAccountTap: _openAccount,
                            onStyleSelected: (model) {
                              _styleRequest = QrStyleRequest(model);
                              _selectArea(1);
                            },
                          )
                        else
                          const SizedBox.shrink(),
                        if (_visitedAreas.contains(1))
                          QrCreatePage(
                            styleRequest: _styleRequest,
                            service: _creationService,
                            capabilities: _capabilities,
                            onRecordCreated: () =>
                                setState(() => _historyRefreshToken++),
                          )
                        else
                          const SizedBox.shrink(),
                        if (_visitedAreas.contains(2))
                          QrScanPage(
                            isActive: _selectedIndex == 2,
                            repository: widget.repository,
                            onRecordRead: () =>
                                setState(() => _historyRefreshToken++),
                          )
                        else
                          const SizedBox.shrink(),
                        if (_visitedAreas.contains(3))
                          QrOcrPage(
                            repository: widget.repository,
                            onRecordSaved: () =>
                                setState(() => _historyRefreshToken++),
                          )
                        else
                          const SizedBox.shrink(),
                        if (_visitedAreas.contains(4))
                          QrOrganizePage(
                            repository: widget.repository,
                            refreshToken: _historyRefreshToken,
                            isActive: _selectedIndex == 4,
                            capabilities: _capabilities,
                            notice: _buildSyncNotice(),
                          )
                        else
                          const SizedBox.shrink(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: useRail
              ? null
              : NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectArea,
                  destinations: [
                    for (final area in _areas) _bottomDestination(area),
                  ],
                ),
        );
      },
    );
  }

  Widget? _buildSyncNotice() {
    final sync = widget.syncService;
    final userId = _userId;
    if (sync == null || userId == null) return null;
    return QrSyncNoticeCard(
      syncService: sync,
      ownerId: userId,
      canPostponeImport: true,
    );
  }

  NavigationDestination _bottomDestination(_Area area) {
    return NavigationDestination(
      icon: Icon(area.icon, key: ValueKey('nav-${area.label.toLowerCase()}')),
      selectedIcon: Icon(area.selectedIcon),
      label: area.label,
    );
  }

  NavigationRailDestination _railDestination(_Area area) {
    return NavigationRailDestination(
      icon: Icon(area.icon, key: ValueKey('nav-${area.label.toLowerCase()}')),
      selectedIcon: Icon(area.selectedIcon),
      label: Text(area.label),
    );
  }
}

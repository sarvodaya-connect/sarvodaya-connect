import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../l10n/record_l10n.dart';
import '../society_record/record_widgets.dart';
import '../society_record/society_record_api.dart' show SocietyRecordException;
import '../theme/app_theme.dart';
import '../widgets/state_views.dart';
import 'economy_l10n.dart';
import 'economy_models.dart';
import 'economy_widgets.dart';
import 'member_business_api.dart';
import '../society_record/officer_view.dart';

/// Issue #274 copy (V6 M06pm, M06pm0, M06bm, M06dm, M06em, M06bi, M06bp,
/// M06bo, M06bq), in English for now. Sinhala and Tamil follow in #108,
/// which moves these strings into the catalogs. Industry, product, unit and
/// status names already come from the translated catalogue.
abstract final class MemberBusinessText {
  static const societyTab = 'Society Businesses';
  static const memberTab = 'Member Businesses';
  static const add = 'Add a Member Business';
  static const emptyTitle = 'No Member Businesses Yet';
  static const emptyManage =
      'Add a business run by an individual member, like coir mats or sweets.';
  static const emptyView = 'No member businesses have been added yet.';
  static const viewOnly =
      'Only the society’s Society Officer adds and changes member businesses.';
  static const loadFailed = 'Member Businesses Could Not Load';
  static const detailTitle = 'Business Details';
  static const detailSubtitle = 'Member Business';
  static const member = 'Member';
  static const industry = 'Industry';
  static const products = 'Products';
  static const status = 'Status';
  static const description = 'Description';
  static const infoOnlyTitle = 'Information Only';
  static const infoOnlyBody = 'No sales, stock or accounts are kept.';
  static const back = 'Back';
  static const edit = 'Edit';
  static const formSubtitle = 'Village Economic Profile';
  static const addTitle = 'Add a Member Business';
  static const editTitle = 'Edit Member Business';
  static const businessName = 'Business Name';
  static const memberWho = 'Member Who Runs It';
  static const memberName = 'Member’s Name';
  static const memberNic = 'Member’s NIC';
  static const nicHint = '9 digits and V or X, or 12 digits';
  static const memberNote =
      'Only eligible members. Elders’ and children’s groups are not included in the Village Economic Profile.';
  static const productsOrItems = 'Products or Items';
  static const productsHelp = 'Choose one or more under the industry.';
  static const chooseIndustryFirst = 'Choose an Industry First';
  static const shortDescription = 'Short Description';
  static const optional = '(Optional)';
  static const operatingStatus = 'Operating Status';
  static const cancel = 'Cancel';
  static const saveBusiness = 'Save Business';
  static const saveChanges = 'Save Changes';
  static const eligibilityTitle =
      'Eligibility Rule · Pending Client Confirmation';
  static const eligibilityBody =
      'Elders’ and children’s groups are left out of the member choice here only. They stay in society records and activity reporting.';
  static const describeIndustry = 'Describe the Industry';
  static const newKindTitle = 'Is This a New Kind of Business?';
  static const newKindBody =
      'If several societies have it, HQ can add it to the list. Your business stays under Other until HQ decides.';
  static const askHq = 'Ask HQ to Add This Industry';
  static const askHqTitle = 'Ask HQ to Add an Industry';
  static const askHqBody =
      'Asking HQ to add an industry opens once HQ’s review process is agreed. For now, choose Other and describe the industry.';
  static const chooseOther = 'Choose Other';
  static const ok = 'OK';
  // M06bi
  static const chooseIndustry = 'Choose an Industry';
  static const searchIndustries = 'Search industries, for example “fish”';
  static const otherIndustry = 'Other (Describe It)';
  static const cantFind = 'Can’t Find the Industry? Ask HQ to Add It';
  static const searchNote =
      'Search also finds products, for example “curd” finds Livestock and Dairy.';
  static const noMatch = 'No industry matches. Choose Other and describe it.';
  // M06bp
  static const productsSubtitle =
      'Choose all that this business makes or sells.';
  static const searchProducts = 'Search products';
  static const otherProduct = 'Other Product (Describe It)';
  static const describeProduct = 'Describe the Product';
  static const describeProductError = 'Describe the other product';
  static const addProducts = 'Add Products';
  // Validation
  static const nameError = 'Enter the business name';
  static const memberNameError = 'Enter the member’s name';
  static const nicError =
      'Enter the member’s NIC: 9 digits and V or X, or 12 digits';
  static const industryError = 'Choose an industry';
  static const otherError =
      'Describe the industry in at least 10 characters, for example “Bee keeping and honey”.';
  static const fixFirst = 'Fix the highlighted fields first.';
  static const stale =
      'Someone else changed this business. Reload to see the latest, then make your change again.';
  static const reload = 'Reload';

  static String productsFor(String industry) => 'Products for $industry';
  static String chosen(int count) => '$count chosen';
  static String addCount(int count) =>
      count == 1 ? 'Add 1 Product' : 'Add $count Products';
  static String countedIn(String unit) => 'counted in $unit';
  static String nicLine(String masked) => 'NIC $masked';
  static String keepNic(String masked) =>
      'Leave empty to keep the saved NIC ($masked).';
  static String characters(int used) => '$used of at least 10 characters';
  static String updated(String at, String who) => 'Updated $at by $who';
}

/// A representative icon for each industry in the shared catalogue.
IconData industryIcon(String code) => switch (code) {
  'AGRICULTURE' => Icons.grass,
  'LIVESTOCK_DAIRY' => Icons.local_drink_outlined,
  'FISHERIES' => Icons.set_meal_outlined,
  'FOOD_PROCESSING' => Icons.cookie_outlined,
  'TEXTILES_GARMENTS' => Icons.checkroom_outlined,
  'HANDICRAFTS' => Icons.brush_outlined,
  'SERVICES' => Icons.storefront_outlined,
  _ => Icons.more_horiz,
};

/// The industry, or what the officer typed for Other.
String memberIndustry(AppLocalizations l, MemberBusiness b) =>
    b.industry == 'OTHER' && b.otherIndustry != null
    ? b.otherIndustry!
    : l.industryName(b.industry);

/// "Coir mats, coir rope", with the typed name for Other.
String memberProducts(AppLocalizations l, MemberBusiness b) => [
  for (final p in b.products)
    p == 'OTHER' && b.otherProduct != null ? b.otherProduct! : l.productName(p),
].join(', ');

const _caps = TextStyle(
  fontSize: 10.5,
  fontWeight: FontWeight.w800,
  letterSpacing: 0.6,
);

class _NoteBox extends StatelessWidget {
  const _NoteBox({
    required this.title,
    required this.body,
    this.warning = false,
  });
  final String title;
  final String body;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final (bg, line, fg) = warning
        ? (AppColors.warningSoft, const Color(0xFFE8D28A), AppColors.warning)
        : (
            AppColors.bannerTemporaryBg,
            AppColors.bannerTemporaryLine,
            AppColors.bannerTemporaryText,
          );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _caps.copyWith(color: fg)),
          const SizedBox(height: 3),
          Text(body, style: TextStyle(fontSize: 13, color: fg)),
        ],
      ),
    );
  }
}

/// V6 M06pm / M06pm0: the member businesses of a society, under the
/// Village Economic Profile's "Member businesses" tab.
class MemberBusinessesSection extends StatefulWidget {
  const MemberBusinessesSection({
    super.key,
    required this.api,
    required this.societyId,
  });

  final MemberBusinessApi api;
  final String societyId;

  @override
  State<MemberBusinessesSection> createState() =>
      _MemberBusinessesSectionState();
}

class _MemberBusinessesSectionState extends State<MemberBusinessesSection> {
  late Future<MemberBusinessList> _list = widget.api.list(widget.societyId);

  void _reload() {
    setState(() {
      _list = widget.api.list(widget.societyId);
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _reload();
  }

  void _add() => _open(
    MemberBusinessFormScreen(api: widget.api, societyId: widget.societyId),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return FutureBuilder<MemberBusinessList>(
      future: _list,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final error = snapshot.error;
          if (error is SocietyRecordException &&
              (error.status == 403 || error.status == 404)) {
            return NoAccessView(
              title: l.vepNoAccessTitle,
              message: l.vepNoAccess,
            );
          }
          return RecordNote(
            icon: Icons.error_outline,
            tone: NoteTone.error,
            title: MemberBusinessText.loadFailed,
            message: l.recordError(error!),
          );
        }
        final list = snapshot.data;
        if (list == null) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return Column(
          key: const ValueKey('memberBusinesses.section'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (list.businesses.isEmpty) ...[
              RecordCard(
                key: const ValueKey('memberBusinesses.empty'),
                children: [
                  const SizedBox(height: 8),
                  const Center(
                    child: Icon(
                      Icons.storefront_outlined,
                      size: 40,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Center(
                    child: Text(
                      MemberBusinessText.emptyTitle,
                      style: RecordStyle.cardTitle,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    list.canManage
                        ? MemberBusinessText.emptyManage
                        : MemberBusinessText.emptyView,
                    textAlign: TextAlign.center,
                    style: RecordStyle.body,
                  ),
                  if (list.canManage) ...[
                    const SizedBox(height: 14),
                    FilledButton(
                      key: const ValueKey('memberBusinesses.addEmpty'),
                      onPressed: _add,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text(MemberBusinessText.add),
                    ),
                  ],
                ],
              ),
            ] else ...[
              for (final b in list.businesses) ...[
                _MemberBusinessCard(
                  business: b,
                  onOpen: () => _open(
                    MemberBusinessDetailScreen(
                      api: widget.api,
                      businessId: b.id,
                      canManage: list.canManage,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (list.canManage)
                OutlinedButton.icon(
                  key: const ValueKey('memberBusinesses.add'),
                  onPressed: _add,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text(MemberBusinessText.add),
                ),
            ],
            if (!list.canManage) ...[
              const SizedBox(height: 10),
              const RecordNote(
                icon: Icons.lock_outline,
                message: MemberBusinessText.viewOnly,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _MemberBusinessCard extends StatelessWidget {
  const _MemberBusinessCard({required this.business, required this.onOpen});
  final MemberBusiness business;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final b = business;
    final products = memberProducts(l, b);
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        key: ValueKey('memberBusinesses.card.${b.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Society Officer: the industry's icon (V6 changes).
              if (isSocietyOfficerView(context)) ...[
                IndustryBadge(b.industry),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.name, style: RecordStyle.cardTitle),
                    const SizedBox(height: 2),
                    // Only the masked NIC is ever shown in lists.
                    Text(
                      '${b.memberName} · ${MemberBusinessText.nicLine(b.nicMasked)}',
                      style: RecordStyle.caption,
                    ),
                    Text(
                      [
                        memberIndustry(l, b),
                        if (products.isNotEmpty) products,
                      ].join(' · '),
                      style: RecordStyle.caption,
                    ),
                    const SizedBox(height: 6),
                    BusinessStatusChip(b.status),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// V6 M06dm: the business, its member (NIC masked, with a recorded reveal),
/// industry, products, status and description.
class MemberBusinessDetailScreen extends StatefulWidget {
  const MemberBusinessDetailScreen({
    super.key,
    required this.api,
    required this.businessId,
    required this.canManage,
  });

  final MemberBusinessApi api;
  final String businessId;
  final bool canManage;

  @override
  State<MemberBusinessDetailScreen> createState() =>
      _MemberBusinessDetailScreenState();
}

class _MemberBusinessDetailScreenState
    extends State<MemberBusinessDetailScreen> {
  late Future<MemberBusiness> _business = widget.api.detail(widget.businessId);

  void _reload() {
    setState(() {
      _business = widget.api.detail(widget.businessId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return FutureBuilder<MemberBusiness>(
      future: _business,
      builder: (context, snapshot) {
        final b = snapshot.data;
        return Scaffold(
          appBar: recordFormAppBar(
            context,
            title: MemberBusinessText.detailTitle,
            subtitle: MemberBusinessText.detailSubtitle,
          ),
          body: snapshot.hasError
              ? StateMessage(
                  icon: Icons.error_outline,
                  tone: StateTone.error,
                  title: MemberBusinessText.loadFailed,
                  message: l.recordError(snapshot.error!),
                  primaryLabel: l.commonTryAgain,
                  onPrimary: _reload,
                )
              : b == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    RecordCard(
                      key: const ValueKey('memberBusiness.detail'),
                      children: [
                        Text(
                          b.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _Row(
                          MemberBusinessText.member,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(b.memberName),
                              _NicReveal(
                                key: const ValueKey('memberBusiness.nic'),
                                masked: b.nicMasked,
                                reveal: () => widget.api.revealNic(b.id),
                              ),
                            ],
                          ),
                        ),
                        _Row(
                          MemberBusinessText.industry,
                          text: memberIndustry(l, b),
                        ),
                        _Row(
                          MemberBusinessText.products,
                          text: b.products.isEmpty ? '—' : memberProducts(l, b),
                        ),
                        _Row(
                          MemberBusinessText.status,
                          text: l.statusName(b.status),
                        ),
                        _Row(
                          MemberBusinessText.description,
                          text: b.description ?? '—',
                        ),
                        const SizedBox(height: 6),
                        Text(
                          MemberBusinessText.updated(
                            l.savedAt(b.updatedAt),
                            b.updatedBy ?? '—',
                          ),
                          style: RecordStyle.caption,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const _NoteBox(
                      title: MemberBusinessText.infoOnlyTitle,
                      body: MemberBusinessText.infoOnlyBody,
                    ),
                  ],
                ),
          bottomNavigationBar: b == null
              ? null
              : BottomActionBar(
                  secondary: widget.canManage
                      ? OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(MemberBusinessText.back),
                        )
                      : null,
                  primary: widget.canManage
                      ? FilledButton(
                          key: const ValueKey('memberBusiness.edit'),
                          onPressed: () async {
                            final saved = await Navigator.of(context)
                                .push<bool>(
                                  MaterialPageRoute(
                                    builder: (_) => MemberBusinessFormScreen(
                                      api: widget.api,
                                      societyId: b.societyId,
                                      business: b,
                                    ),
                                  ),
                                );
                            if (saved == true && mounted) _reload();
                          },
                          child: const Text(MemberBusinessText.edit),
                        )
                      : OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text(MemberBusinessText.back),
                        ),
                ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, {this.text, this.child});
  final String label;
  final String? text;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 96, child: Text(label, style: RecordStyle.label)),
        Expanded(child: child ?? Text(text ?? '')),
      ],
    ),
  );
}

/// The masked NIC; tapping shows the full NIC for 30 seconds. The API checks
/// scope and records every reveal; it hides again when the app leaves the
/// screen or goes to the background.
class _NicReveal extends StatefulWidget {
  const _NicReveal({super.key, required this.masked, required this.reveal});
  final String masked;
  final Future<String> Function() reveal;

  @override
  State<_NicReveal> createState() => _NicRevealState();
}

class _NicRevealState extends State<_NicReveal> with WidgetsBindingObserver {
  String? _nic;
  Timer? _timer;
  bool _busy = false;

  /// Moved on whenever the NIC is hidden by leaving the app, so a reveal
  /// that was still on its way then is dropped, never shown on return.
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) {
      _generation++;
      _timer?.cancel();
      setState(() => _nic = null);
    }
  }

  Future<void> _toggle() async {
    if (_nic != null) {
      _timer?.cancel();
      setState(() => _nic = null);
      return;
    }
    setState(() => _busy = true);
    final generation = _generation;
    try {
      final nic = await widget.reveal();
      // Hidden by going to the background meanwhile: a new tap is needed.
      if (!mounted || generation != _generation) return;
      setState(() => _nic = nic);
      _timer = Timer(const Duration(seconds: 30), () {
        if (mounted) setState(() => _nic = null);
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.recordError(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton(
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(48, 40),
      ),
      onPressed: _busy ? null : _toggle,
      child: Text(
        _busy
            ? context.l10n.excoNicLoading
            : _nic ?? context.l10n.excoNicShow(widget.masked),
      ),
    ),
  );
}

/// V6 M06bi: a searchable industry list with icons. The search also matches
/// product names. Other is listed, and asking HQ for a new industry waits
/// for HQ's review process. Returns the chosen industry code.
Future<String?> showIndustryPicker(BuildContext context, {String? selected}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _IndustryPicker(selected: selected),
    );

class _IndustryPicker extends StatefulWidget {
  const _IndustryPicker({this.selected});
  final String? selected;

  @override
  State<_IndustryPicker> createState() => _IndustryPickerState();
}

class _IndustryPickerState extends State<_IndustryPicker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(AppLocalizations l, String code, String query) {
    if (query.isEmpty) return true;
    if (l.industryName(code).toLowerCase().contains(query)) return true;
    return economyProducts.any(
      (p) =>
          p.industry == code &&
          l.productName(p.code).toLowerCase().contains(query),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final query = _search.text.trim().toLowerCase();
    final industries = [
      for (final code in economyIndustries)
        if (code != 'OTHER' && _matches(l, code, query)) code,
    ];
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                MemberBusinessText.chooseIndustry,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('industryPicker.search'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: MemberBusinessText.searchIndustries,
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView(
                  children: [
                    if (industries.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          MemberBusinessText.noMatch,
                          style: RecordStyle.body,
                        ),
                      ),
                    for (final code in [...industries, 'OTHER'])
                      ListTile(
                        key: ValueKey('industryPicker.$code'),
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: widget.selected == code
                                ? AppColors.navIndicator
                                : AppColors.stateGrey,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(industryIcon(code), size: 20),
                        ),
                        title: Text(
                          code == 'OTHER'
                              ? MemberBusinessText.otherIndustry
                              : l.industryName(code),
                          style: TextStyle(
                            fontWeight: widget.selected == code
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: widget.selected == code
                                ? AppColors.forest
                                : AppColors.ink,
                          ),
                        ),
                        trailing: widget.selected == code
                            ? const Icon(Icons.check, color: AppColors.forest)
                            : null,
                        onTap: () => Navigator.of(context).pop(code),
                      ),
                    TextButton.icon(
                      key: const ValueKey('industryPicker.askHq'),
                      style: TextButton.styleFrom(
                        alignment: Alignment.centerLeft,
                      ),
                      onPressed: () async {
                        final other = await showAskHqDialog(context);
                        if (other && context.mounted) {
                          Navigator.of(context).pop('OTHER');
                        }
                      },
                      icon: const Icon(Icons.add),
                      label: const Text(MemberBusinessText.cantFind),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      MemberBusinessText.searchNote,
                      style: RecordStyle.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// V6 M06bq waits for HQ's review process, so this explains it and offers
/// Other instead. True when the officer chooses Other.
Future<bool> showAskHqDialog(BuildContext context) async {
  final other = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      key: const ValueKey('askHq.dialog'),
      title: const Text(MemberBusinessText.askHqTitle),
      content: const Text(MemberBusinessText.askHqBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text(MemberBusinessText.ok),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text(MemberBusinessText.chooseOther),
        ),
      ],
    ),
  );
  return other == true;
}

/// V6 M06bp: the products of the chosen industry, as a searchable
/// multi-select with the unit each is counted in, and Other with a name.
class ProductPickerScreen extends StatefulWidget {
  const ProductPickerScreen({
    super.key,
    required this.industry,
    required this.selected,
    this.otherProduct,
  });

  final String industry;
  final List<String> selected;
  final String? otherProduct;

  @override
  State<ProductPickerScreen> createState() => _ProductPickerScreenState();
}

class _ProductPickerScreenState extends State<ProductPickerScreen> {
  late final _chosen = {...widget.selected};
  late final _other = TextEditingController(text: widget.otherProduct ?? '');
  final _search = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _other.dispose();
    _search.dispose();
    super.dispose();
  }

  void _done() {
    setState(() => _tried = true);
    if (_chosen.contains('OTHER') && _other.text.trim().isEmpty) return;
    Navigator.of(context).pop((
      products: [
        for (final p in economyProducts)
          if (_chosen.contains(p.code)) p.code,
      ],
      otherProduct: _chosen.contains('OTHER') ? _other.text.trim() : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final query = _search.text.trim().toLowerCase();
    final products = [
      for (final p in economyProducts)
        if (p.industry == widget.industry &&
            (query.isEmpty ||
                l.productName(p.code).toLowerCase().contains(query)))
          p,
    ];
    Widget row(String code, String label, String? unit) {
      final on = _chosen.contains(code);
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: on ? AppColors.mintSoft : AppColors.surface,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: on ? AppColors.leaf : AppColors.line),
            borderRadius: BorderRadius.circular(10),
          ),
          child: CheckboxListTile(
            key: ValueKey('productPicker.$code'),
            controlAffinity: ListTileControlAffinity.leading,
            value: on,
            onChanged: (value) => setState(
              () => value == true ? _chosen.add(code) : _chosen.remove(code),
            ),
            title: Text(
              label,
              style: TextStyle(fontWeight: on ? FontWeight.w700 : null),
            ),
            secondary: unit == null
                ? null
                : Text(
                    MemberBusinessText.countedIn(
                      l.unitName(unit).toLowerCase(),
                    ),
                    style: RecordStyle.caption,
                  ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: recordFormAppBar(
        context,
        title: MemberBusinessText.productsOrItems,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(
            MemberBusinessText.productsFor(l.industryName(widget.industry)),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            MemberBusinessText.productsSubtitle,
            style: RecordStyle.body,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('productPicker.search'),
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: MemberBusinessText.searchProducts,
            ),
          ),
          const SizedBox(height: 12),
          for (final p in products) row(p.code, l.productName(p.code), p.unit),
          row('OTHER', MemberBusinessText.otherProduct, null),
          if (_chosen.contains('OTHER'))
            TextField(
              key: const ValueKey('productPicker.other'),
              controller: _other,
              maxLength: maxOtherText,
              decoration: InputDecoration(
                labelText: '${MemberBusinessText.describeProduct} *',
                errorText: _tried && _other.text.trim().isEmpty
                    ? MemberBusinessText.describeProductError
                    : null,
              ),
            ),
          const SizedBox(height: 6),
          Text(
            MemberBusinessText.chosen(_chosen.length),
            key: const ValueKey('productPicker.count'),
            style: const TextStyle(
              color: AppColors.forest,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        secondary: OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(MemberBusinessText.cancel),
        ),
        primary: FilledButton(
          key: const ValueKey('productPicker.done'),
          onPressed: _done,
          child: Text(
            _chosen.isEmpty
                ? MemberBusinessText.addProducts
                : MemberBusinessText.addCount(_chosen.length),
          ),
        ),
      ),
    );
  }
}

typedef ProductChoice = ({List<String> products, String? otherProduct});

/// V6 M06bm (add) and M06em (edit): the business name, the member who runs
/// it with their NIC, the industry (M06bi; Other needs a description, M06bo),
/// products (M06bp), a short description and the operating status. Leaving
/// with unsaved changes asks first.
class MemberBusinessFormScreen extends StatefulWidget {
  const MemberBusinessFormScreen({
    super.key,
    required this.api,
    required this.societyId,
    this.business,
  });

  final MemberBusinessApi api;
  final String societyId;

  /// Null to add a business.
  final MemberBusiness? business;

  @override
  State<MemberBusinessFormScreen> createState() =>
      _MemberBusinessFormScreenState();
}

class _MemberBusinessFormScreenState extends State<MemberBusinessFormScreen> {
  late MemberBusiness? _before = widget.business;
  late final _name = TextEditingController(text: _before?.name ?? '');
  late final _member = TextEditingController(text: _before?.memberName ?? '');
  final _nic = TextEditingController();
  late final _otherIndustry = TextEditingController(
    text: _before?.otherIndustry ?? '',
  );
  late final _description = TextEditingController(
    text: _before?.description ?? '',
  );
  late String? _industry = _before?.industry;
  late List<String> _products = [...?_before?.products];
  late String? _otherProduct = _before?.otherProduct;
  late String _status = _before?.status ?? 'OPERATING';
  bool _tried = false;
  bool _saving = false;
  bool _stale = false;
  String? _error;

  bool get _editing => widget.business != null;

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _member, _nic, _otherIndustry, _description]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _member, _nic, _otherIndustry, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _nameError =>
      _name.text.trim().length < 2 ? MemberBusinessText.nameError : null;
  String? get _memberError => _member.text.trim().length < 2
      ? MemberBusinessText.memberNameError
      : null;
  String? get _nicError {
    final nic = _nic.text.trim();
    if (nic.isEmpty) return _editing ? null : MemberBusinessText.nicError;
    return memberNicPattern.hasMatch(nic) ? null : MemberBusinessText.nicError;
  }

  String? get _industryError =>
      _industry == null ? MemberBusinessText.industryError : null;
  String? get _otherError =>
      _industry == 'OTHER' && _otherIndustry.text.trim().length < 10
      ? MemberBusinessText.otherError
      : null;

  bool get _valid => [
    _nameError,
    _memberError,
    _nicError,
    _industryError,
    _otherError,
  ].every((e) => e == null);

  MemberBusinessInput get _input => MemberBusinessInput(
    name: _name.text,
    memberName: _member.text,
    memberNic: _nic.text.trim().isEmpty ? null : _nic.text,
    industry: _industry!,
    otherIndustry: _otherIndustry.text,
    products: _products,
    otherProduct: _otherProduct,
    description: _description.text,
    status: _status,
  );

  bool get _dirty {
    final b = _before;
    if (b == null) {
      return _name.text.isNotEmpty ||
          _member.text.isNotEmpty ||
          _nic.text.isNotEmpty ||
          _industry != null ||
          _description.text.isNotEmpty ||
          _status != 'OPERATING';
    }
    if (_industry == null) return true;
    final changes = _input.changesFrom(b)..remove('version');
    return changes.isNotEmpty;
  }

  Future<void> _save() async {
    setState(() => _tried = true);
    if (!_valid || _saving) {
      if (!_valid) setState(() => _error = MemberBusinessText.fixFirst);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final before = _before;
      if (before == null) {
        await widget.api.create(widget.societyId, _input);
      } else {
        await widget.api.update(before.id, _input.changesFrom(before));
      }
      if (mounted) Navigator.of(context).pop(true);
    } on SocietyRecordException catch (error) {
      if (!mounted) return;
      setState(() {
        _stale = error.status == 409;
        _error = _stale
            ? MemberBusinessText.stale
            : context.l10n.recordError(error);
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// After a 409: the latest saved version. Fields the officer changed keep
  /// their typing; the others take the latest values, so a retry never
  /// sends back an older value and undoes someone else's edit.
  Future<void> _reloadLatest() async {
    final before = _before;
    if (before == null || _saving) return;
    final changed = _input.changesFrom(before).keys.toSet()
      ..remove('version')
      ..remove('memberNic');
    final MemberBusiness latest;
    try {
      latest = await widget.api.detail(before.id);
    } on SocietyRecordException catch (error) {
      // The conflict and Reload stay, with what went wrong this time.
      if (mounted) setState(() => _error = context.l10n.recordError(error));
      return;
    }
    if (!mounted) return;
    void rebase(TextEditingController field, String key, String? value) {
      if (!changed.contains(key)) field.text = value ?? '';
    }

    setState(() {
      rebase(_name, 'name', latest.name);
      rebase(_member, 'memberName', latest.memberName);
      rebase(_otherIndustry, 'otherIndustry', latest.otherIndustry);
      rebase(_description, 'description', latest.description);
      if (!changed.contains('status')) _status = latest.status;
      if (!changed.contains('industry')) {
        // Products belong to an industry: the officer's product choice stays
        // only while the industry is still the one they chose them for.
        final sameIndustry = latest.industry == _industry;
        _industry = latest.industry;
        if (!sameIndustry ||
            !(changed.contains('products') ||
                changed.contains('otherProduct'))) {
          _products = [...latest.products];
          _otherProduct = latest.otherProduct;
        }
      }
      _before = latest;
      _stale = false;
      _error = null;
    });
  }

  Future<void> _close() async {
    if (!_dirty || await confirmDiscard(context)) {
      if (mounted) Navigator.of(context).pop(false);
    }
  }

  Future<void> _chooseIndustry() async {
    if (_saving) return;
    final code = await showIndustryPicker(context, selected: _industry);
    if (code == null || !mounted) return;
    setState(() {
      if (code != _industry) {
        // Products belong to an industry, so a new industry starts afresh.
        _products = [];
        _otherProduct = null;
      }
      _industry = code;
    });
  }

  Future<void> _chooseProducts() async {
    final industry = _industry;
    if (industry == null || _saving) return;
    final choice = await Navigator.of(context).push<ProductChoice>(
      MaterialPageRoute(
        builder: (_) => ProductPickerScreen(
          industry: industry,
          selected: _products,
          otherProduct: _otherProduct,
        ),
      ),
    );
    if (choice == null || !mounted) return;
    setState(() {
      _products = choice.products;
      _otherProduct = choice.otherProduct;
    });
  }

  Widget _label(String text, {bool required = false, bool optional = false}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(
          TextSpan(
            text: text,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            children: [
              if (required)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: AppColors.danger),
                ),
              if (optional)
                const TextSpan(
                  text: ' ${MemberBusinessText.optional}',
                  style: TextStyle(fontWeight: FontWeight.w400),
                ),
            ],
          ),
        ),
      );

  Widget _tile({
    required Key key,
    required String text,
    IconData? icon,
    required VoidCallback? onTap,
    String? error,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: error != null ? AppColors.danger : AppColors.line,
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: ListTile(
          key: key,
          minTileHeight: 52,
          enabled: onTap != null,
          leading: icon == null ? null : Icon(icon, size: 20),
          title: Text(text),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 12),
          child: Text(
            error,
            style: const TextStyle(color: AppColors.danger, fontSize: 12),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final productNames = [
      for (final p in _products)
        p == 'OTHER' && _otherProduct != null
            ? _otherProduct!
            : l.productName(p),
    ];
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        appBar: recordFormAppBar(
          context,
          title: _editing
              ? MemberBusinessText.editTitle
              : MemberBusinessText.addTitle,
          subtitle: MemberBusinessText.formSubtitle,
          onClose: _close,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            if (_error != null) ...[
              RecordNote(
                key: const ValueKey('memberBusinessForm.error'),
                icon: Icons.error_outline,
                tone: NoteTone.error,
                message: _error!,
              ),
              if (_stale)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const ValueKey('memberBusinessForm.reload'),
                    onPressed: _saving ? null : _reloadLatest,
                    child: const Text(MemberBusinessText.reload),
                  ),
                ),
              const SizedBox(height: 12),
            ],
            _label(MemberBusinessText.businessName, required: true),
            TextField(
              key: const ValueKey('memberBusinessForm.name'),
              enabled: !_saving,
              controller: _name,
              maxLength: maxBusinessName,
              decoration: InputDecoration(
                counterText: '',
                errorText: _tried ? _nameError : null,
              ),
            ),
            const SizedBox(height: 14),
            _label(MemberBusinessText.memberWho, required: true),
            TextField(
              key: const ValueKey('memberBusinessForm.member'),
              enabled: !_saving,
              controller: _member,
              maxLength: 150,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.people_outline, size: 20),
                labelText: MemberBusinessText.memberName,
                counterText: '',
                errorText: _tried ? _memberError : null,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('memberBusinessForm.nic'),
              enabled: !_saving,
              controller: _nic,
              maxLength: 12,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: MemberBusinessText.memberNic,
                hintText: MemberBusinessText.nicHint,
                helperText: _editing
                    ? MemberBusinessText.keepNic(_before!.nicMasked)
                    : null,
                helperMaxLines: 2,
                counterText: '',
                errorText: (_tried || _nic.text.isNotEmpty) ? _nicError : null,
                errorMaxLines: 2,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              MemberBusinessText.memberNote,
              style: RecordStyle.caption,
            ),
            const SizedBox(height: 14),
            _label(MemberBusinessText.industry, required: true),
            _tile(
              key: const ValueKey('memberBusinessForm.industry'),
              icon: _industry == null ? null : industryIcon(_industry!),
              text: _industry == null
                  ? MemberBusinessText.chooseIndustry
                  : l.industryName(_industry!),
              onTap: _saving ? null : _chooseIndustry,
              error: _tried ? _industryError : null,
            ),
            if (_industry == 'OTHER') ...[
              const SizedBox(height: 12),
              _label(MemberBusinessText.describeIndustry, required: true),
              TextField(
                key: const ValueKey('memberBusinessForm.otherIndustry'),
                enabled: !_saving,
                controller: _otherIndustry,
                maxLength: maxOtherText,
                maxLines: 2,
                decoration: InputDecoration(
                  counterText: '',
                  helperText: MemberBusinessText.characters(
                    _otherIndustry.text.trim().length,
                  ),
                  errorText: _tried ? _otherError : null,
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: 10),
              const _NoteBox(
                title: MemberBusinessText.newKindTitle,
                body: MemberBusinessText.newKindBody,
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                key: const ValueKey('memberBusinessForm.askHq'),
                onPressed: () => showAskHqDialog(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text(MemberBusinessText.askHq),
              ),
            ],
            const SizedBox(height: 14),
            _label(MemberBusinessText.productsOrItems),
            _tile(
              key: const ValueKey('memberBusinessForm.products'),
              text: _industry == null
                  ? MemberBusinessText.chooseIndustryFirst
                  : productNames.isEmpty
                  ? MemberBusinessText.addProducts
                  : productNames.join(', '),
              onTap: _industry == null || _saving ? null : _chooseProducts,
            ),
            const SizedBox(height: 4),
            const Text(
              MemberBusinessText.productsHelp,
              style: RecordStyle.caption,
            ),
            const SizedBox(height: 14),
            _label(MemberBusinessText.shortDescription, optional: true),
            TextField(
              key: const ValueKey('memberBusinessForm.description'),
              enabled: !_saving,
              controller: _description,
              maxLength: maxBusinessDescription,
              maxLines: 3,
            ),
            const SizedBox(height: 8),
            _label(MemberBusinessText.operatingStatus, required: true),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final status in businessStatuses)
                  ChoiceChip(
                    key: ValueKey('memberBusinessForm.status.$status'),
                    label: Text(l.statusName(status)),
                    selected: _status == status,
                    // Nothing changes while a save is on its way.
                    onSelected: _saving
                        ? null
                        : (_) => setState(() => _status = status),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const _NoteBox(
              warning: true,
              title: MemberBusinessText.eligibilityTitle,
              body: MemberBusinessText.eligibilityBody,
            ),
          ],
        ),
        bottomNavigationBar: BottomActionBar(
          secondary: OutlinedButton(
            onPressed: _close,
            child: const Text(MemberBusinessText.cancel),
          ),
          primary: FilledButton(
            key: const ValueKey('memberBusinessForm.save'),
            onPressed: _saving ? null : _save,
            child: Text(
              _editing
                  ? MemberBusinessText.saveChanges
                  : MemberBusinessText.saveBusiness,
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../drafts/draft_store.dart';
import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../society_record/record_widgets.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../widgets/state_views.dart';
import 'location_service.dart';
import 'society_setup_api.dart';

enum _Step { society, code, location }

/// Where the location step is.
enum _Place {
  /// Why location is needed, before the phone's own prompt.
  explain,
  capturing,
  captured,
  denied,
  deniedForever,
  serviceOff,
  failed,
}

/// Issue #271 (V6): first-sign-in setup for a Society Officer, after the
/// founder welcome and before Home. Confirm the assigned society, check its S
/// number on the server, then record its location once (or continue
/// without). Steps already done are kept, encrypted on the phone, if the app
/// is closed part-way, and the whole setup is skipped once it is finished.
class SocietySetupScreen extends StatefulWidget {
  const SocietySetupScreen({super.key, required this.societyId});

  final String societyId;

  @override
  State<SocietySetupScreen> createState() => _SocietySetupScreenState();
}

class _SocietySetupScreenState extends State<SocietySetupScreen> {
  final _code = TextEditingController();
  var _loading = true;
  String? _loadError;
  String? _name;
  String? _localName;
  String? _district;

  var _step = _Step.society;
  var _place = _Place.explain;
  var _wrongSociety = false;
  var _resumed = false;
  var _busy = false;
  String? _verifiedCode;
  CapturedLocation? _location;

  /// A problem with the current step, shown under it.
  String? _error;
  var _mismatch = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  DemoStore get _store => DemoScope.read(context);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final store = _store;
    final l = context.l10n;
    try {
      final record = await store.societyRecords.fetchRecord(widget.societyId);
      final saved = await store.drafts.read(
        DraftKind.societySetup,
        widget.societyId,
      );
      if (!mounted) return;
      final data = saved?.data ?? const <String, dynamic>{};
      final code = data['code'] as String?;
      final location = data['location'] as Map<String, dynamic>?;
      setState(() {
        _loading = false;
        _name = record.nameEn;
        _localName = record.nameLocal;
        _district = record.districtName;
        _resumed = data['confirmed'] == true;
        _verifiedCode = code;
        if (code != null) _code.text = code;
        _location = location == null
            ? null
            : CapturedLocation.fromJson(location);
        _step = code != null
            ? _Step.location
            : data['confirmed'] == true
            ? _Step.code
            : _Step.society;
        _place = _location != null ? _Place.captured : _Place.explain;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = l.setupLoadFailed;
        });
      }
    }
  }

  /// Keeps the steps done so far, so an interruption does not lose them.
  void _save() {
    _store.drafts.save(DraftKind.societySetup, widget.societyId, {
      'confirmed': true,
      'code': ?_verifiedCode,
      if (_location != null) 'location': _location!.toJson(),
    });
  }

  String _problem(SetupException error) {
    final l = context.l10n;
    if (error.offline) return l.setupOffline;
    if (error.status == null || error.status! >= 500) return l.setupServerError;
    if (error.mismatch) return l.setupCodeMismatch;
    return l.apiError(error.message, status: error.status);
  }

  void _confirm() {
    setState(() {
      _step = _Step.code;
      _error = null;
    });
    _save();
  }

  Future<void> _verify() async {
    final l = context.l10n;
    final code = _code.text.trim();
    if (code.isEmpty) {
      setState(() => _error = l.setupCodeEmpty);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _mismatch = false;
    });
    try {
      await _store.societySetup.verify(widget.societyId, code);
      if (!mounted) return;
      setState(() {
        _verifiedCode = code;
        _step = _Step.location;
      });
      _save();
    } on SetupException catch (error) {
      if (mounted) {
        setState(() {
          _error = _problem(error);
          _mismatch = error.mismatch;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// "Allow location": the phone's prompt only after the explanation.
  Future<void> _allow() async {
    final service = _store.location;
    setState(() {
      _busy = true;
      _error = null;
    });
    var access = await service.check();
    if (access == LocationAccess.denied) access = await service.request();
    if (!mounted) return;
    setState(() => _busy = false);
    switch (access) {
      case LocationAccess.granted:
        await _capture();
      case LocationAccess.denied:
        setState(() => _place = _Place.denied);
      case LocationAccess.deniedForever:
        setState(() => _place = _Place.deniedForever);
      case LocationAccess.serviceOff:
        setState(() => _place = _Place.serviceOff);
    }
  }

  Future<void> _capture() async {
    setState(() {
      _place = _Place.capturing;
      _error = null;
    });
    try {
      final location = await _store.location.capture();
      if (!mounted) return;
      // The API accepts 0.1–5,000 m. A reading outside that is not sent:
      // it counts as a capture that failed, so the officer can try again.
      if (!location.withinAcceptedAccuracy) {
        setState(() => _place = _Place.failed);
        return;
      }
      setState(() {
        _location = location;
        _place = _Place.captured;
      });
      _save();
    } on LocationCaptureException {
      if (mounted) setState(() => _place = _Place.failed);
    }
  }

  Future<void> _openSettings() async {
    final opened = await _store.location.openSettings(
      locationServices: _place == _Place.serviceOff,
    );
    if (!opened && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.setupSettingsHelp)));
    }
  }

  /// Finishes setup, with the location or without it.
  Future<void> _finish({required bool withLocation}) async {
    final store = _store;
    final code = _verifiedCode;
    if (code == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await store.societySetup.complete(
        widget.societyId,
        code,
        location: withLocation ? _location : null,
      );
      await store.drafts.discard(DraftKind.societySetup, widget.societyId);
      store.finishSocietySetup();
    } on SetupException catch (error) {
      if (!mounted) return;
      // A 400 is either the S number (the assignment changed) or the location
      // the server would not accept. Check the S number again to tell which.
      if (error.mismatch && withLocation && await _stillMatches(store, code)) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _location = null;
          _place = _Place.explain;
          _error = context.l10n.setupLocationRejected;
        });
        _save();
        return;
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _problem(error);
        // The S number no longer matches (the assignment changed): check it again.
        if (error.mismatch) {
          _verifiedCode = null;
          _step = _Step.code;
          _mismatch = true;
        }
      });
    }
  }

  /// Whether the verified S number still matches the assigned society.
  Future<bool> _stillMatches(DemoStore store, String code) async {
    try {
      await store.societySetup.verify(widget.societyId, code);
      return true;
    } on SetupException {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final Widget body;
    if (_loading) {
      body = Center(
        child: CircularProgressIndicator(semanticsLabel: l.stateLoading),
      );
    } else if (_loadError != null) {
      body = StateMessage(
        icon: Icons.cloud_off_outlined,
        tone: StateTone.offline,
        isAlert: true,
        title: l.setupLoadFailedTitle,
        message: _loadError!,
        primaryLabel: l.commonTryAgain,
        onPrimary: _load,
        secondaryLabel: l.setupSignOut,
        onSecondary: _store.signOut,
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text(
            l.setupStepOf(
              l.number(_step.index + 1),
              l.number(_Step.values.length),
            ),
            style: RecordStyle.sectionLabel,
          ),
          const SizedBox(height: 6),
          if (_resumed && _step != _Step.society) ...[
            RecordNote(icon: Icons.history, message: l.setupResumed),
            const SizedBox(height: 12),
          ],
          ...switch (_step) {
            _Step.society => _society(),
            _Step.code => _codeStep(),
            _Step.location => _locationStep(),
          },
          if (_error != null) ...[
            const SizedBox(height: 12),
            RecordNote(
              icon: Icons.error_outline,
              tone: NoteTone.error,
              message: _error!,
            ),
            if (_mismatch) ...[
              const SizedBox(height: 8),
              Text(l.setupCodeMismatchHelp, style: RecordStyle.body),
            ],
          ],
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(l.setupTitle),
      ),
      body: SafeArea(child: body),
    );
  }

  Widget _heading(String text) => Semantics(
    header: true,
    child: Text(text, style: RecordStyle.screenTitle),
  );

  List<Widget> _society() {
    final l = context.l10n;
    if (_wrongSociety) {
      return [
        _heading(l.setupWrongSocietyTitle),
        const SizedBox(height: 8),
        Text(l.setupWrongSocietyBody, style: RecordStyle.body),
        const SizedBox(height: 20),
        FilledButton(onPressed: _store.signOut, child: Text(l.setupSignOut)),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => setState(() => _wrongSociety = false),
          child: Text(l.commonBack),
        ),
      ];
    }
    return [
      _heading(l.setupConfirmTitle),
      const SizedBox(height: 8),
      Text(l.setupConfirmBody, style: RecordStyle.body),
      const SizedBox(height: 14),
      RecordCard(
        children: [
          // The full name, never shortened.
          Text(_name ?? '', style: RecordStyle.cardTitle),
          if (_localName?.isNotEmpty ?? false) ...[
            const SizedBox(height: 2),
            Text(_localName!, style: RecordStyle.body),
          ],
          if (_district?.isNotEmpty ?? false) ...[
            const SizedBox(height: 4),
            Text(l.setupDistrict(_district!), style: RecordStyle.caption),
          ],
        ],
      ),
      const SizedBox(height: 20),
      FilledButton(onPressed: _confirm, child: Text(l.setupConfirmYes)),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => setState(() => _wrongSociety = true),
        child: Text(l.setupConfirmNo),
      ),
    ];
  }

  List<Widget> _codeStep() {
    final l = context.l10n;
    return [
      _heading(l.setupCodeTitle),
      const SizedBox(height: 8),
      Text(l.setupCodeBody(_name ?? ''), style: RecordStyle.body),
      const SizedBox(height: 14),
      TextField(
        controller: _code,
        enabled: !_busy,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _verify(),
        style: recordInputStyle,
        decoration: InputDecoration(labelText: l.setupCodeLabel),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _busy ? null : _verify,
        child: Text(_busy ? l.setupChecking : l.setupCodeCheck),
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _busy
            ? null
            : () => setState(() {
                _step = _Step.society;
                _error = null;
                _mismatch = false;
              }),
        child: Text(l.commonBack),
      ),
    ];
  }

  List<Widget> _locationStep() {
    final l = context.l10n;
    final skip = OutlinedButton(
      onPressed: _busy ? null : () => _finish(withLocation: false),
      child: Text(l.setupLocationSkip),
    );
    Widget problem(String title, String body, List<Widget> actions) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(title),
        const SizedBox(height: 8),
        Text(body, style: RecordStyle.body),
        const SizedBox(height: 20),
        ...actions,
        const SizedBox(height: 8),
        skip,
      ],
    );
    final content = switch (_place) {
      _Place.explain => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(l.setupLocationTitle),
          const SizedBox(height: 8),
          Text(l.setupLocationWhy, style: RecordStyle.body),
          const SizedBox(height: 10),
          RecordNote(icon: Icons.place_outlined, message: l.setupLocationWhere),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _busy ? null : _allow,
            icon: const Icon(Icons.my_location, size: 18),
            label: Text(l.setupLocationAllow),
          ),
          const SizedBox(height: 8),
          skip,
        ],
      ),
      _Place.capturing => Semantics(
        liveRegion: true,
        child: Column(
          children: [
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
            const SizedBox(height: 14),
            Text(l.setupCapturing, style: RecordStyle.body),
          ],
        ),
      ),
      _Place.captured => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(l.setupCapturedTitle),
          const SizedBox(height: 8),
          RecordCard(
            color: AppColors.mintSoft,
            children: [
              Text(
                l.setupAccuracy(l.number(_location!.accuracyMeters.round())),
                style: RecordStyle.value,
              ),
              const SizedBox(height: 4),
              Text(
                '${_location!.latitude.toStringAsFixed(5)}, '
                '${_location!.longitude.toStringAsFixed(5)}',
                style: RecordStyle.caption,
              ),
            ],
          ),
          if (_location!.accuracyMeters > 100) ...[
            const SizedBox(height: 10),
            RecordNote(
              icon: Icons.info_outline,
              tone: NoteTone.warning,
              message: l.setupLowAccuracy,
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : () => _finish(withLocation: true),
            child: Text(_busy ? l.setupFinishing : l.setupUseLocation),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy ? null : _capture,
            child: Text(l.setupCaptureAgain),
          ),
        ],
      ),
      _Place.denied => problem(l.setupDeniedTitle, l.setupDeniedBody, [
        FilledButton(onPressed: _allow, child: Text(l.commonTryAgain)),
      ]),
      _Place.deniedForever => problem(
        l.setupDeniedTitle,
        l.setupDeniedForeverBody,
        [
          FilledButton(
            onPressed: _openSettings,
            child: Text(l.setupOpenSettings),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _allow, child: Text(l.commonTryAgain)),
        ],
      ),
      _Place.serviceOff => problem(
        l.setupServiceOffTitle,
        l.setupServiceOffBody,
        [
          FilledButton(
            onPressed: _openSettings,
            child: Text(l.setupOpenSettings),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _allow, child: Text(l.commonTryAgain)),
        ],
      ),
      _Place.failed => problem(l.setupFailedTitle, l.setupFailedBody, [
        FilledButton(onPressed: _capture, child: Text(l.commonTryAgain)),
      ]),
    };
    return [content];
  }
}

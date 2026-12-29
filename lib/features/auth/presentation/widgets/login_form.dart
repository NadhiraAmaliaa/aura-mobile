import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/widgets/aura_snack_bar.dart';
import '../../data/models/university_model.dart';
import '../../data/models/user_model.dart';
import '../providers/auth_notifier.dart';
import '../providers/auth_state.dart';
import '../providers/login_notifier.dart';
import '../providers/university_providers.dart';
import 'login_style.dart';
import 'university_picker.dart';

/// The login form: university picker + identifier + password, wired to
/// [LoginNotifier]. Stateful so it can own the text controllers, the selected
/// university, and the password-visibility toggle. The identifier field is
/// named after the chosen institution's type (NIM, NISN, Nomor Pekerja, ...).
class LoginForm extends ConsumerStatefulWidget {
  const LoginForm({super.key});

  @override
  ConsumerState<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends ConsumerState<LoginForm> {
  final _formKey = GlobalKey<FormState>();
  final _nimFieldKey = GlobalKey<FormFieldState<String>>();
  final _nimController = TextEditingController();
  final _passwordController = TextEditingController();

  int? _universityId;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    // Arrived here because the server ended the session: say so, once.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!ref.read(sessionExpiredNoticeProvider.notifier).consume()) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          auraSnackBar(
            'Sesi Anda telah berakhir. Silakan masuk kembali.',
            tone: AuraSnackTone.warning,
          ),
        );
    });
  }

  @override
  void dispose() {
    _nimController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Picks the institution. The identifier field is named after it; when the
  /// field already shows its message, the message is checked again once the
  /// field is rebuilt, so it names the new institution's identifier too.
  void _changeUniversity(int? id) {
    setState(() => _universityId = id);
    if (_nimFieldKey.currentState?.hasError ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nimFieldKey.currentState?.validate();
      });
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    await ref
        .read(loginProvider.notifier)
        .submit(
          universityId: _universityId!,
          nim: _nimController.text.trim(),
          password: _passwordController.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final universitiesAsync = ref.watch(universitiesProvider);
    final loginState = ref.watch(loginProvider);
    // Signed in, but still on this page: the user's offline data is being
    // prepared before Home opens (see the router). The form stays busy
    // through it, so sign-in reads as one step, with no other loading page.
    final preparing = ref.watch(
      authProvider.select((state) => state.value is Authenticated),
    );
    final isSubmitting = loginState.isLoading || preparing;
    // The identifier is named by the chosen institution's type (NIM, NISN,
    // Nomor Pekerja, ...); "Nomor Identitas" until one is chosen, or when an
    // older server does not say.
    final identifierLabel = _identifierLabelFor(
      universitiesAsync.value,
      _universityId,
    );
    final identifierName = 'Username ($identifierLabel)';

    // Surface login failures as a SnackBar without rebuilding into an error UI.
    ref.listen<AsyncValue<void>>(loginProvider, (previous, next) {
      if (next case AsyncError(:final error)) {
        final message = error is AppException
            ? error.message
            : 'Terjadi kesalahan yang tidak terduga.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(auraSnackBar(message, tone: AuraSnackTone.error));
      }
    });

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _UniversityField(
            universitiesAsync: universitiesAsync,
            value: _universityId,
            enabled: !isSubmitting,
            onChanged: _changeUniversity,
            onRetry: () => ref.invalidate(universitiesProvider),
          ),
          const SizedBox(height: _fieldGap),
          Semantics(
            label: identifierName,
            child: TextFormField(
              key: _nimFieldKey,
              controller: _nimController,
              enabled: !isSubmitting,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hint: _Placeholder(identifierName, enabled: !isSubmitting),
                prefixIcon: const _FieldIcon(Icons.badge_outlined),
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Masukkan $identifierLabel Anda.'
                  : null,
            ),
          ),
          const SizedBox(height: _fieldGap),
          Semantics(
            label: 'Password',
            child: TextFormField(
              controller: _passwordController,
              enabled: !isSubmitting,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => isSubmitting ? null : _submit(),
              decoration: InputDecoration(
                hint: _Placeholder('Password', enabled: !isSubmitting),
                prefixIcon: const _FieldIcon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (value) => (value == null || value.isEmpty)
                  ? 'Masukkan password Anda.'
                  : null,
            ),
          ),
          const SizedBox(height: 24),
          _LoginButton(
            busy: isSubmitting,
            onPressed: isSubmitting ? null : _submit,
          ),
        ],
      ),
    );
  }
}

/// Space between two fields.
const double _fieldGap = 14;

/// A field's name, shown inside it in place of the empty value; it never
/// floats. Screen readers skip it and hear the [Semantics] label around the
/// field instead, which stays when the field is filled.
/// The name of the chosen institution's participant identifier, or "Nomor
/// Identitas" before a choice or when the server does not give one.
String _identifierLabelFor(List<University>? universities, int? id) {
  final label = universities
      ?.where((university) => university.id == id)
      .firstOrNull
      ?.identifierLabel
      ?.trim();
  return label == null || label.isEmpty
      ? InstitutionType.genericIdentifierLabel
      : label;
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.text, {required this.enabled});

  final String text;
  final bool enabled;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: LoginStyle.placeholder(enabled: enabled),
    ),
  );
}

/// A field's leading icon, set on a compact soft-blue rounded square. Its
/// colour comes from the decorator, so it dims with the field while a login
/// is in flight.
class _FieldIcon extends StatelessWidget {
  const _FieldIcon(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 9, end: 14),
    // The decorator gives its prefix icon a 48dp minimum height; centring
    // the tile keeps it square instead of stretching it to that height.
    child: Center(
      widthFactor: 1,
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: LoginStyle.iconTile,
          borderRadius: BorderRadius.circular(10),
        ),
        child: SizedBox.square(dimension: 36, child: Icon(icon, size: 20)),
      ),
    ),
  );
}

/// The wide navy pill: a [FilledButton] (focus, keyboard and semantics
/// included) laid over the gradient, with a soft shadow beneath it.
class _LoginButton extends StatelessWidget {
  const _LoginButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const ShapeDecoration(
        shape: StadiumBorder(),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            LoginStyle.buttonTop,
            Color(0xFF144A82),
            LoginStyle.buttonBottom,
          ],
          stops: [0, 0.5, 1],
        ),
        shadows: [
          BoxShadow(
            color: Color(0x471E558D),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
          BoxShadow(
            color: Color(0x1F1E558D),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          disabledForegroundColor: Colors.white,
          shadowColor: Colors.transparent,
          minimumSize: const Size.fromHeight(54),
          shape: const StadiumBorder(),
        ),
        child: busy
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Styled here, not via ButtonStyle.textStyle, so the label
                  // keeps the theme's font. Flexible, so very large text
                  // shortens the label rather than overflowing the pill.
                  Flexible(
                    child: Text(
                      'Login',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                  SizedBox(width: 10),
                  Icon(Icons.arrow_forward_rounded, size: 22),
                ],
              ),
      ),
    );
  }
}

/// The University field, reflecting the loading/error/data states of
/// [universitiesProvider]. Once the list is in, tapping it opens the
/// searchable university picker; while loading, after a failure, or when no
/// university is open for login, it says so, with the spinner or a Retry
/// button where the chevron sits.
///
/// It validates in every state, so the form never submits without a
/// university.
class _UniversityField extends StatelessWidget {
  const _UniversityField({
    required this.universitiesAsync,
    required this.value,
    required this.enabled,
    required this.onChanged,
    required this.onRetry,
  });

  final AsyncValue<List<University>> universitiesAsync;
  final int? value;
  final bool enabled;
  final ValueChanged<int?> onChanged;
  final VoidCallback onRetry;

  static const _noneOpen =
      'Belum ada institusi pendidikan yang tersedia untuk login.';

  @override
  Widget build(BuildContext context) {
    return FormField<int>(
      initialValue: value,
      validator: (selected) =>
          selected == null ? 'Pilih institusi pendidikan Anda.' : null,
      builder: (field) => universitiesAsync.when(
        loading: () => _UniversityStatus(
          errorText: field.errorText,
          trailing: const Center(
            widthFactor: 1,
            heightFactor: 1,
            child: SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                semanticsLabel: 'Memuat institusi pendidikan',
              ),
            ),
          ),
        ),
        error: (_, _) => _UniversityStatus(
          errorText: 'Gagal memuat institusi pendidikan.',
          trailing: _RetryButton(onRetry),
        ),
        data: (universities) => universities.isEmpty
            ? _UniversityStatus(
                message: _noneOpen,
                // The reason turns into the error when they try to log in.
                errorText: field.hasError ? _noneOpen : null,
                trailing: _RetryButton(onRetry),
              )
            : _UniversityPickerField(
                universities: universities,
                selected: field.value,
                enabled: enabled,
                errorText: field.errorText,
                onPicked: (id) {
                  field.didChange(id);
                  onChanged(id);
                },
              ),
      ),
    );
  }
}

/// The University field while there is nothing to pick from.
class _UniversityStatus extends StatelessWidget {
  const _UniversityStatus({
    required this.trailing,
    this.message,
    this.errorText,
  });

  final Widget trailing;
  final String? message;
  final String? errorText;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Institusi Pendidikan',
    child: InputDecorator(
      isEmpty: true,
      decoration: InputDecoration(
        hint: const _Placeholder('Institusi Pendidikan', enabled: true),
        prefixIcon: const _FieldIcon(Icons.school_outlined),
        suffixIcon: trailing,
        helperText: message,
        helperMaxLines: 3,
        errorText: errorText,
      ),
      child: const _UniversityName(null, enabled: true),
    ),
  );
}

class _RetryButton extends StatelessWidget {
  const _RetryButton(this.onRetry);

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 6),
    child: TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
  );
}

/// The University field once the list is in: looks like the other fields,
/// shows the chosen university, and opens the picker below itself when
/// tapped.
class _UniversityPickerField extends StatefulWidget {
  const _UniversityPickerField({
    required this.universities,
    required this.selected,
    required this.enabled,
    required this.errorText,
    required this.onPicked,
  });

  final List<University> universities;
  final int? selected;
  final bool enabled;
  final String? errorText;
  final ValueChanged<int> onPicked;

  @override
  State<_UniversityPickerField> createState() => _UniversityPickerFieldState();
}

class _UniversityPickerFieldState extends State<_UniversityPickerField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    String? name;
    for (final university in widget.universities) {
      if (university.id == widget.selected) name = university.name;
    }

    return UniversityPicker(
      universities: widget.universities,
      selected: widget.selected,
      enabled: widget.enabled,
      // Closed without choosing: nothing is reported, the choice stays.
      onSelected: widget.onPicked,
      builder: (context, open, toggle) => Semantics(
        container: true,
        button: true,
        enabled: widget.enabled,
        expanded: open,
        label: 'Institusi Pendidikan',
        value: name,
        child: InkWell(
          onTap: toggle,
          onFocusChange: (focused) => setState(() => _focused = focused),
          borderRadius: BorderRadius.circular(LoginStyle.fieldRadius),
          // Ink would sit under the field's fill; the field's own border
          // shows focus and an open list instead.
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          child: InputDecorator(
            isEmpty: name == null,
            isFocused: open || _focused,
            decoration: InputDecoration(
              enabled: widget.enabled,
              hint: _Placeholder(
                'Institusi Pendidikan',
                enabled: widget.enabled,
              ),
              prefixIcon: const _FieldIcon(Icons.school_outlined),
              // Points up while the list is open below.
              suffixIcon: AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: const Icon(Icons.keyboard_arrow_down_rounded, size: 26),
              ),
              errorText: widget.errorText,
            ),
            child: _UniversityName(name, enabled: widget.enabled),
          ),
        ),
      ),
    );
  }
}

/// The chosen university's name, on one line like a typed value. Read out
/// as the field's value instead.
class _UniversityName extends StatelessWidget {
  const _UniversityName(this.name, {required this.enabled});

  final String? name;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyLarge!;
    return ExcludeSemantics(
      child: Text(
        // A space, not '', while empty: an empty line has no baseline, and
        // the placeholder lines up with this one.
        name ?? ' ',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: enabled
            ? style
            : style.copyWith(color: LoginStyle.ink.withValues(alpha: 0.5)),
      ),
    );
  }
}

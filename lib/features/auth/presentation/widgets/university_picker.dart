import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/models/university_model.dart';
import 'login_style.dart';

/// Builds the field the picker opens from: [open] while its list shows;
/// [toggle] opens or closes the list, and is null while the picker is
/// disabled.
typedef UniversityFieldBuilder =
    Widget Function(BuildContext context, bool open, VoidCallback? toggle);

/// The searchable list of universities, opening as a popover just below the
/// University field that [builder] builds, and staying attached to it.
///
/// Tapping a university reports its id to [onSelected] and closes the list.
/// Tapping outside it (the field included), Escape or back closes it and
/// keeps the previous choice. It opens without the keyboard, which only
/// comes up once the search is tapped; search filters [universities] — the
/// list the page already loaded — on the device.
///
/// The list always opens below the field. When the field sits too low for
/// it (a short screen, or the keyboard coming up), the page scrolls the
/// field up as far as it can, and the list moves with it.
class UniversityPicker extends StatefulWidget {
  const UniversityPicker({
    super.key,
    required this.universities,
    required this.selected,
    required this.enabled,
    required this.onSelected,
    required this.builder,
  });

  final List<University> universities;
  final int? selected;
  final bool enabled;
  final ValueChanged<int> onSelected;
  final UniversityFieldBuilder builder;

  @override
  State<UniversityPicker> createState() => _UniversityPickerState();
}

/// A light navy dim over the page while the list is open. The field the
/// list belongs to stays clear of it.
const _dim = Color(0x260E2240);

const _panelBorder = Color(0xFFDCE6F1);
const _searchFill = Color(0xFFF2F6FB);
const _searchBorder = Color(0xFFDCE6F1);
const _searchHint = Color(0xFF5E6F8A);

/// Background of the current choice's row.
const _selectedRow = Color(0xFFEAF2FC);

const double _panelRadius = 18;
const double _innerRadius = 12;

/// Space between the field and the list.
const double _gap = 8;

/// Closest the list comes to the screen's edges, the status bar and the
/// keyboard.
const double _edge = 8;

/// Tallest the list grows.
const double _maxHeight = 400;

/// Lower-cased, trimmed, with runs of spaces made single: what search
/// compares, so "  gadjah  MADA " finds "Universitas Gadjah Mada".
String _normalize(String text) =>
    text.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// Heights inside the list, which grow with the text size.
class _Sizes {
  _Sizes.of(BuildContext context)
    : _scale = MediaQuery.textScalerOf(context).scale(16) / 16;

  final double _scale;

  /// The search field and the space around it.
  double get search => 8 + 26 + 24 * _scale + 6;

  /// One university's row, on one line.
  double get row => math.max(52.0, 22 * _scale + 16) + 2;
}

class _UniversityPickerState extends State<UniversityPicker>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _portal = OverlayPortalController();
  final _searchFocus = FocusNode(debugLabel: 'University search');
  late final AnimationController _animation;
  late final CurvedAnimation _fade;
  late final Animation<Offset> _slide;

  /// Open or opening; false as soon as the list starts to close.
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
      reverseDuration: const Duration(milliseconds: 120),
    )..addStatusListener(_onStatus);
    _fade = CurvedAnimation(
      parent: _animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _slide = Tween(
      begin: const Offset(0, -0.025),
      end: Offset.zero,
    ).animate(_fade);
  }

  @override
  void didUpdateWidget(UniversityPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Logging in locks the field: its list goes too.
    if (!widget.enabled && _open) _close();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fade.dispose();
    _animation.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// The keyboard coming or going: the list fits itself to the room left,
  /// and the page scrolls to give it more.
  @override
  void didChangeMetrics() {
    if (!_open) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _makeRoom());
  }

  void _onStatus(AnimationStatus status) {
    if (status.isDismissed) _portal.hide();
  }

  void _toggle() => _open ? _close() : _show();

  void _show() {
    if (_open || !widget.enabled) return;
    // A text field left focused would bring its keyboard back as the list
    // closes; the list itself opens without one.
    final focus = FocusManager.instance.primaryFocus;
    if (focus != null && focus is! FocusScopeNode && !_owns(focus)) {
      focus.unfocus();
    }
    WidgetsBinding.instance.addObserver(this);
    setState(() => _open = true);
    _portal.show();
    _animation.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => _makeRoom());
  }

  void _close() {
    if (!_open) return;
    // The keyboard goes with the list, and no field on the page takes it.
    _searchFocus.unfocus();
    WidgetsBinding.instance.removeObserver(this);
    setState(() => _open = false);
    _animation.reverse();
  }

  void _select(University university) {
    _close();
    if (university.id != widget.selected) widget.onSelected(university.id);
  }

  /// Whether [focus] is the field's own, or the search's.
  bool _owns(FocusNode focus) =>
      focus.context?.findAncestorStateOfType<_UniversityPickerState>() == this;

  /// Where the list may go: inside the screen, clear of the status bar and
  /// of the keyboard (or the gesture bar), with a little margin.
  Rect _usableArea(BuildContext context, Size screen) {
    final padding = MediaQuery.paddingOf(context);
    // The page's own MediaQuery leaves the keyboard out, the Scaffold having
    // made room for it; the view still knows how tall it is.
    final view = View.of(context);
    final keyboard = view.viewInsets.bottom / view.devicePixelRatio;
    return Rect.fromLTRB(
      padding.left + _edge,
      padding.top + _edge,
      screen.width - padding.right - _edge,
      screen.height - math.max(keyboard, padding.bottom) - _edge,
    );
  }

  /// Tall enough for every university (or the no-match message), up to
  /// [_maxHeight], and the same while searching.
  double _preferredHeight(_Sizes sizes) => math.min(
    sizes.search + math.max(widget.universities.length, 2.5) * sizes.row + 8,
    _maxHeight,
  );

  /// How far the page can still scroll the field up: as far as its content
  /// goes, and no further than the top of [area].
  double _scrollRoom(ScrollPosition? page, Rect field, Rect area) {
    if (page == null || !page.hasContentDimensions || !page.hasPixels) {
      return 0;
    }
    return math.max(
      0,
      math.min(page.maxScrollExtent - page.pixels, field.top - area.top),
    );
  }

  /// Just below the field and as wide as it, tall enough for the list.
  Rect _panelRect(BuildContext context, Rect field, Rect area) {
    final sizes = _Sizes.of(context);
    final preferred = _preferredHeight(sizes);
    final minimum = math.min(sizes.search + sizes.row + 8, preferred);
    // The room below the field once the page has scrolled to make more (it
    // does so as the list opens, or as the keyboard comes up). The list
    // keeps that height while the page scrolls, moving with the field.
    final room =
        area.bottom -
        field.bottom -
        _gap +
        _scrollRoom(Scrollable.maybeOf(context)?.position, field, area);
    final height = math.max(minimum, math.min(room, preferred));
    // Only when even that is too little does the list reach over the
    // field's lower edge.
    final top = field.bottom + _gap - math.max(0.0, height - room);
    return Rect.fromLTWH(field.left, top, field.width, height);
  }

  /// Scrolls the page so the list has its full height below the field, as
  /// far as the page can scroll and without taking the field past the top.
  void _makeRoom() {
    if (!mounted || !_open) return;
    final box = context.findRenderObject();
    final page = Scrollable.maybeOf(context)?.position;
    if (box is! RenderBox || !box.hasSize || page == null) return;
    final field = box.localToGlobal(Offset.zero) & box.size;
    final area = _usableArea(context, MediaQuery.sizeOf(context));
    final short =
        field.bottom +
        _gap +
        _preferredHeight(_Sizes.of(context)) -
        area.bottom;
    final shift = math.min(short, _scrollRoom(page, field, area));
    if (shift < 1) return;
    page.animateTo(
      page.pixels + shift,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_open,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: OverlayPortal.overlayChildLayoutBuilder(
        controller: _portal,
        overlayChildBuilder: _buildOverlay,
        child: widget.builder(context, _open, widget.enabled ? _toggle : null),
      ),
    );
  }

  Widget _buildOverlay(BuildContext context, OverlayChildLayoutInfo info) {
    final transform = info.childPaintTransform;
    // The field is not on screen.
    if (transform.determinant() == 0) return const SizedBox.shrink();
    final field = MatrixUtils.transformRect(
      transform,
      Offset.zero & info.childSize,
    );
    final area = _usableArea(context, info.overlaySize);

    return BlockSemantics(
      child: Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: _fade,
              child: CustomPaint(
                painter: _Dim(
                  RRect.fromRectAndRadius(
                    field,
                    const Radius.circular(LoginStyle.fieldRadius),
                  ),
                ),
                child: ModalBarrier(
                  onDismiss: _close,
                  semanticsLabel: MaterialLocalizations.of(
                    context,
                  ).modalBarrierDismissLabel,
                ),
              ),
            ),
          ),
          Positioned.fromRect(
            rect: _panelRect(context, field, area),
            child: FadeTransition(
              opacity: _fade,
              child: SlideTransition(
                position: _slide,
                child: Actions(
                  actions: {
                    DismissIntent: CallbackAction<DismissIntent>(
                      onInvoke: (_) {
                        _close();
                        return null;
                      },
                    ),
                  },
                  child: _Panel(
                    child: _UniversityList(
                      universities: widget.universities,
                      selected: widget.selected,
                      searchFocus: _searchFocus,
                      onChoose: _select,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dims the page, all but [hole]: the field the list belongs to.
class _Dim extends CustomPainter {
  const _Dim(this.hole);

  final RRect hole;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(hole),
    Paint()..color = _dim,
  );

  @override
  bool shouldRepaint(_Dim oldDelegate) => oldDelegate.hole != hole;
}

/// The white card the list sits on, outlined and softly lifted off the
/// page.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  static const _radius = BorderRadius.all(Radius.circular(_panelRadius));

  @override
  Widget build(BuildContext context) => Semantics(
    scopesRoute: true,
    namesRoute: true,
    explicitChildNodes: true,
    label: 'Pilih institusi pendidikan',
    child: DecoratedBox(
      decoration: const ShapeDecoration(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: _radius,
          side: BorderSide(color: _panelBorder),
        ),
        shadows: [
          BoxShadow(
            color: Color(0x2917487C),
            blurRadius: 28,
            offset: Offset(0, 14),
          ),
          BoxShadow(
            color: Color(0x1417487C),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: _radius, child: child),
    ),
  );
}

/// The search field above the universities matching it.
class _UniversityList extends StatefulWidget {
  const _UniversityList({
    required this.universities,
    required this.selected,
    required this.searchFocus,
    required this.onChoose,
  });

  final List<University> universities;
  final int? selected;
  final FocusNode searchFocus;
  final ValueChanged<University> onChoose;

  @override
  State<_UniversityList> createState() => _UniversityListState();
}

class _UniversityListState extends State<_UniversityList> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _selectedRowKey = GlobalKey();
  late List<String> _names = _namesOf(widget.universities);
  String _query = '';

  /// Whether rows have scrolled up under the search, which then shows a
  /// hairline below it.
  bool _scrolledUnder = false;

  static List<String> _namesOf(List<University> universities) => [
    for (final university in universities) _normalize(university.name),
  ];

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearch);
    _scroll.addListener(_onScroll);
    final index = widget.universities.indexWhere(
      (u) => u.id == widget.selected,
    );
    if (index > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(index));
    }
  }

  @override
  void didUpdateWidget(_UniversityList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.universities, oldWidget.universities)) {
      _names = _namesOf(widget.universities);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onSearch() {
    final query = _normalize(_search.text);
    setState(() {
      if (query == _query) return;
      _query = query;
      // New results start from the top.
      _scrolledUnder = false;
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  void _onScroll() {
    final scrolledUnder = _scroll.offset > 0.5;
    if (scrolledUnder != _scrolledUnder) {
      setState(() => _scrolledUnder = scrolledUnder);
    }
  }

  /// Scrolls the current choice into view when the list opens.
  void _reveal(int index, {bool retry = true}) {
    if (!mounted || !_scroll.hasClients) return;
    final row = _selectedRowKey.currentContext?.findRenderObject();
    if (row != null) {
      _scroll.position.ensureVisible(row, alignment: 0.4);
    } else if (retry) {
      // Not built yet, being further down: jump near it first.
      _scroll.jumpTo(math.min(index * 54.0, _scroll.position.maxScrollExtent));
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _reveal(index, retry: false),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _query;
    final matches = query.isEmpty
        ? widget.universities
        : [
            for (var i = 0; i < _names.length; i++)
              if (_names[i].contains(query)) widget.universities[i],
          ];
    final sizes = _Sizes.of(context);

    return Theme(
      // Soft navy press and focus feedback in place of the default grey.
      data: Theme.of(context).copyWith(
        splashColor: LoginStyle.navy.withValues(alpha: 0.10),
        highlightColor: LoginStyle.navy.withValues(alpha: 0.06),
        hoverColor: LoginStyle.navy.withValues(alpha: 0.04),
        focusColor: LoginStyle.navy.withValues(alpha: 0.10),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // With less room than the search and a sliver of the list, the
          // whole card scrolls instead of squeezing.
          final floor = sizes.search + 48;
          final height = constraints.maxHeight;
          return SingleChildScrollView(
            physics: height < floor
                ? const ClampingScrollPhysics()
                : const NeverScrollableScrollPhysics(),
            child: SizedBox(
              height: math.max(height, floor),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 5),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: _scrolledUnder
                              ? _panelBorder
                              : _panelBorder.withValues(alpha: 0),
                        ),
                      ),
                    ),
                    child: _SearchField(
                      controller: _search,
                      focusNode: widget.searchFocus,
                    ),
                  ),
                  Expanded(
                    // Keeps row highlights inside the list as it scrolls.
                    child: Material(
                      type: MaterialType.transparency,
                      child: matches.isEmpty
                          ? _NoMatches(query: _search.text.trim())
                          : ListView.builder(
                              controller: _scroll,
                              padding: const EdgeInsets.fromLTRB(6, 2, 6, 6),
                              itemCount: matches.length,
                              itemBuilder: (context, i) =>
                                  _option(matches[i], query),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _option(University university, String query) {
    final selected = university.id == widget.selected;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: ListTile(
        key: selected ? _selectedRowKey : null,
        selected: selected,
        onTap: () => widget.onChoose(university),
        minTileHeight: 52,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(_innerRadius)),
        ),
        selectedTileColor: _selectedRow,
        title: _UniversityName(
          university.name,
          query: query,
          selected: selected,
        ),
        trailing: selected
            ? const Icon(Icons.check_rounded, color: LoginStyle.navy, size: 22)
            : null,
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.focusNode});

  final TextEditingController controller;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(_innerRadius)),
      borderSide: BorderSide(color: _searchBorder),
    );
    // Named for screen readers around the field, so the name stays once
    // something is typed (the hint itself goes silent then).
    return Semantics(
      label: 'Cari institusi pendidikan',
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        textInputAction: TextInputAction.search,
        autocorrect: false,
        decoration: InputDecoration(
          hint: const ExcludeSemantics(
            child: Text(
              'Cari institusi pendidikan',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _searchHint, fontSize: 16),
            ),
          ),
          prefixIcon: const Icon(Icons.search_rounded, size: 22),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: controller.clear,
                  color: LoginStyle.label,
                  iconSize: 20,
                  icon: const Icon(Icons.close_rounded),
                ),
          fillColor: _searchFill,
          contentPadding: const EdgeInsetsDirectional.fromSTEB(0, 13, 12, 13),
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: LoginStyle.navy, width: 1.4),
          ),
        ),
      ),
    );
  }
}

/// A university's name, with the part matching the search in bold navy.
class _UniversityName extends StatelessWidget {
  const _UniversityName(
    this.name, {
    required this.query,
    required this.selected,
  });

  final String name;
  final String query;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final lower = name.toLowerCase();
    // Only when lower-casing keeps every character's position.
    final start = query.isEmpty || lower.length != name.length
        ? -1
        : lower.indexOf(query);
    return Text.rich(
      start < 0
          ? TextSpan(text: name)
          : TextSpan(
              children: [
                TextSpan(text: name.substring(0, start)),
                TextSpan(
                  text: name.substring(start, start + query.length),
                  style: const TextStyle(
                    color: LoginStyle.navy,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(text: name.substring(start + query.length)),
              ],
            ),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: selected ? LoginStyle.navy : LoginStyle.ink,
        fontSize: 16,
        height: 1.35,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
    );
  }
}

class _NoMatches extends StatelessWidget {
  const _NoMatches({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
    children: [
      const Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: LoginStyle.iconTile,
            shape: BoxShape.circle,
          ),
          child: SizedBox.square(
            dimension: 40,
            child: Icon(
              Icons.search_off_rounded,
              color: LoginStyle.navy,
              size: 22,
            ),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Semantics(
        liveRegion: true,
        child: const Text(
          'Institusi pendidikan tidak ditemukan',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: LoginStyle.ink,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'Tidak ada yang cocok dengan “$query”. Periksa ejaan atau coba '
        'bagian lain dari nama.',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: LoginStyle.label,
          fontSize: 13.5,
          height: 1.4,
        ),
      ),
    ],
  );
}

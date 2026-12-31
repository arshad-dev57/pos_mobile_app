import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/pos_image.dart';
import 'package:flutter/material.dart';

class CatColors {
  static const brand = Color(0xFF111111);
  static const bg = Color(0xFFF7F7F8);
  static const card = Colors.white;
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const green = Color(0xFF22C55E);
  static const red = Color(0xFFEF4444);
  static const amber = Color(0xFFFDF196);
  static const pillBg = Color(0xFFF1F1F4);
  static const pastelPalette = [
    Color(0xFFFDF196),
    Color(0xFFBCE3F7),
    Color(0xFFC9F2A8),
    Color(0xFFC5B9F5),
    Color(0xFFF9B994),
  ];
}

class PosSubCategory {
  String id;
  String name;
  String code;
  String description;
  String imageUrl;

  PosSubCategory({
    required this.id,
    required this.name,
    this.code = '',
    this.description = '',
    this.imageUrl = '',
  });
}

class PosCategoryNode {
  String id;
  String name;
  String code;
  String description;
  String imageUrl;
  List<PosSubCategory> subCategories;

  PosCategoryNode({
    required this.id,
    required this.name,
    this.code = '',
    this.description = '',
    this.imageUrl = '',
    List<PosSubCategory>? subCategories,
  }) : subCategories = subCategories ?? [];
}

final _categories = <PosCategoryNode>[];

class CategoriesScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;
  const CategoriesScreen({super.key, this.embedded = true, this.onBack});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final _searchCtrl = TextEditingController();
  String _tab = 'cats'; // cats | subs
  bool _searching = false;

  static const _ink = Color(0xff393c50),
      _hint = Color(0xff797f95),
      _blue = Color(0xff146bb5);

  @override
  void initState() {
    super.initState();
    _loadCategories();
    _refreshCategories();
  }

  Future<void> _refreshCategories() async {
    await PosDataService.instance.refreshProductCatalog();
    if (mounted) await _loadCategories();
  }

  Future<void> _loadCategories() async {
    final rows = await PosDataService.instance.loadCategories();
    if (!mounted || rows.isEmpty) return;

    // Build tree whether rows are nested (API tree) or flat (SQLite with parentId)
    final hasNested = rows.any(
      (c) => c['subCategories'] is List || c['children'] is List,
    );
    final nodes = <PosCategoryNode>[];

    if (hasNested) {
      for (final c in rows) {
        final subs = c['subCategories'] ?? c['children'];
        nodes.add(
          PosCategoryNode(
            id: (c['id'] ?? c['_id'] ?? '').toString(),
            name: (c['name'] ?? 'Category').toString(),
            code: (c['code'] ?? '').toString(),
            description: (c['description'] ?? '').toString(),
            imageUrl: (c['image'] ?? c['imageUrl'] ?? '').toString(),
            subCategories: subs is List
                ? subs
                      .whereType<Map>()
                      .map(
                        (s) => PosSubCategory(
                          id: (s['id'] ?? s['_id'] ?? '').toString(),
                          name: (s['name'] ?? '').toString(),
                          code: (s['code'] ?? '').toString(),
                          description: (s['description'] ?? '').toString(),
                          imageUrl: (s['image'] ?? s['imageUrl'] ?? '')
                              .toString(),
                        ),
                      )
                      .toList()
                : [],
          ),
        );
      }
    } else {
      final byId = <String, PosCategoryNode>{};
      final subRows = <Map<String, dynamic>>[];
      for (final c in rows) {
        final id = (c['id'] ?? c['_id'] ?? '').toString();
        final parentId = (c['parentId'] ?? c['parent_id'] ?? '').toString();
        if (id.isEmpty) continue;
        if (parentId.isEmpty) {
          final node = PosCategoryNode(
            id: id,
            name: (c['name'] ?? 'Category').toString(),
            code: (c['code'] ?? '').toString(),
            description: (c['description'] ?? '').toString(),
            imageUrl: (c['image'] ?? c['imageUrl'] ?? '').toString(),
          );
          byId[id] = node;
          nodes.add(node);
        } else {
          subRows.add(c);
        }
      }
      for (final s in subRows) {
        final parentId = (s['parentId'] ?? s['parent_id'] ?? '').toString();
        final parent = byId[parentId];
        if (parent != null) {
          parent.subCategories.add(
            PosSubCategory(
              id: (s['id'] ?? s['_id'] ?? '').toString(),
              name: (s['name'] ?? '').toString(),
              code: (s['code'] ?? '').toString(),
              description: (s['description'] ?? '').toString(),
              imageUrl: (s['image'] ?? s['imageUrl'] ?? '').toString(),
            ),
          );
        }
      }
    }

    setState(() {
      _categories
        ..clear()
        ..addAll(nodes);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  int get _subCount {
    var n = 0;
    for (final c in _categories) {
      n += c.subCategories.length;
    }
    return n;
  }

  Widget _panel(Widget child) => Card(
    margin: EdgeInsets.zero,
    color: Colors.white,
    surfaceTintColor: Colors.white,
    shadowColor: Colors.black38,
    elevation: 3,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  Future<void> _chooseView() async {
    FocusScope.of(context).unfocus();
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'View',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                selected: _tab == 'cats',
                selectedColor: _blue,
                leading: Icon(
                  _tab == 'cats'
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: const Text('Categories'),
                trailing: Text('${_categories.length}'),
                onTap: () => Navigator.pop(ctx, 'cats'),
              ),
              ListTile(
                selected: _tab == 'subs',
                selectedColor: _blue,
                leading: Icon(
                  _tab == 'subs'
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: const Text('Subcategories'),
                trailing: Text('$_subCount'),
                onTap: () => Navigator.pop(ctx, 'subs'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null || choice == _tab) return;
    setState(() => _tab = choice);
  }

  @override
  Widget build(BuildContext context) {
    Widget total(String label, int value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _hint, fontSize: 12)),
        Text(
          '$value',
          style: const TextStyle(
            color: _ink,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: const Color(0xffe5f3ff),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        titleSpacing: 0,
        centerTitle: false,
        leading: BackButton(onPressed: widget.onBack),
        title: _searching
            ? TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                autofocus: true,
                decoration: InputDecoration(
                  hintText: _tab == 'cats'
                      ? 'Name, code or description'
                      : 'Name, code or parent',
                  hintStyle: const TextStyle(fontSize: 14),
                  border: InputBorder.none,
                ),
              )
            : const Text(
                'Categories',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
        actions: [
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            icon: Icon(_searching ? Icons.close : Icons.search, color: _hint),
            onPressed: () {
              if (_searching) {
                _searchCtrl.clear();
              }
              setState(() => _searching = !_searching);
            },
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : FloatingActionButton.extended(
              shape: const StadiumBorder(),
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xffed1539),
              onPressed: () => _openCategoryForm(_tab, null),
              icon: const Icon(Icons.add),
              label: Text(
                _tab == 'cats' ? 'Add Category' : 'Add Subcategory',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff89c8ff), Color(0xffe5f3ff)],
            stops: [0, .12],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 12, 9, 10),
              child: _panel(
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      total('Total Categories', _categories.length),
                      total('Subcategories', _subCount),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          backgroundColor: const Color(0xffedf6ff),
                          foregroundColor: _blue,
                          minimumSize: const Size(0, 32),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: _chooseView,
                        icon: const Icon(Icons.tune, size: 16),
                        label: Text(
                          _tab == 'cats' ? 'Categories' : 'Subcategories',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(child: _list()),
          ],
        ),
      ),
    );
  }

  Widget _list() {
    final q = _searchCtrl.text.trim().toLowerCase();
    if (_tab == 'cats') {
      final rows = _categories.where((c) {
        if (q.isEmpty) return true;
        return '${c.name} ${c.code} ${c.description}'.toLowerCase().contains(q);
      }).toList();
      if (rows.isEmpty) return _empty();
      return RefreshIndicator(
        onRefresh: _refreshCategories,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(9, 2, 9, 100),
          itemCount: rows.length,
          separatorBuilder: (_, _) => const SizedBox(height: 11),
          itemBuilder: (_, i) => _categoryTile(rows[i]),
        ),
      );
    }

    final rows = <(PosCategoryNode, PosSubCategory)>[];
    for (final c in _categories) {
      for (final s in c.subCategories) {
        if (q.isEmpty ||
            '${s.name} ${s.code} ${c.name} ${s.description}'
                .toLowerCase()
                .contains(q)) {
          rows.add((c, s));
        }
      }
    }
    if (rows.isEmpty) return _empty();
    return RefreshIndicator(
      onRefresh: _refreshCategories,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(9, 2, 9, 100),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: 11),
        itemBuilder: (_, i) => _subcategoryTile(rows[i].$1, rows[i].$2),
      ),
    );
  }

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.folder_open_outlined, size: 48, color: CatColors.line),
            const SizedBox(height: 10),
            Text(
              _categories.isEmpty
                  ? 'No categories found'
                  : 'No ${_tab == 'cats' ? 'categories' : 'subcategories'} match this search.',
              style: const TextStyle(color: CatColors.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryTile(PosCategoryNode c) {
    const detail = TextStyle(fontSize: 12, color: _hint);
    return _panel(
      InkWell(
        onTap: () => setState(() => _tab = 'subs'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 10, 0, 0),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 11),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 44,
                      child: _categoryThumb(c.imageUrl),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${c.subCategories.length} subcategories',
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (c.code.isNotEmpty)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .27,
                        ),
                        child: Text(
                          c.code,
                          style: detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      c.description.isEmpty
                          ? 'Tap to view subcategories'
                          : c.description,
                      style: detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit Category',
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: _hint,
                    ),
                    onPressed: () => _openCategoryForm('cats', c),
                  ),
                  IconButton(
                    tooltip: 'Delete Category',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 21,
                      color: _hint,
                    ),
                    onPressed: () => _deleteCategory(c),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _subcategoryTile(PosCategoryNode parent, PosSubCategory s) {
    const detail = TextStyle(fontSize: 12, color: _hint);
    return _panel(
      InkWell(
        onTap: () => _openCategoryForm('subs', s, parent: parent),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 10, 0, 0),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 11),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 44,
                      child: _categoryThumb(s.imageUrl),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            parent.name,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (s.code.isNotEmpty)
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * .27,
                        ),
                        child: Text(
                          s.code,
                          style: detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.description.isEmpty
                          ? 'Parent: ${parent.name}'
                          : s.description,
                      style: detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit Subcategory',
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: _hint,
                    ),
                    onPressed: () =>
                        _openCategoryForm('subs', s, parent: parent),
                  ),
                  IconButton(
                    tooltip: 'Delete Subcategory',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 21,
                      color: _hint,
                    ),
                    onPressed: () => _deleteSubcategory(parent, s),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryThumb(String url) {
    if (url.isNotEmpty) {
      return PosImageView(
        source: url,
        borderRadius: BorderRadius.circular(8),
        fallback: _folderThumb(),
      );
    }
    return _folderThumb();
  }

  Widget _folderThumb() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xffedf6ff),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Icon(Icons.folder_outlined, color: _blue, size: 21),
    );
  }

  // ── Form ────────────────────────────────────────────────────────────
  Future<void> _openCategoryForm(
    String kind,
    dynamic row, {
    PosCategoryNode? parent,
  }) async {
    final isEdit = row != null;
    final nameCtrl = TextEditingController(text: row?.name ?? '');
    final codeCtrl = TextEditingController(text: row?.code ?? '');
    final descCtrl = TextEditingController(text: row?.description ?? '');
    final imageCtrl = TextEditingController(text: row?.imageUrl ?? '');
    String? parentId =
        parent?.id ?? (row is PosSubCategory ? _parentOf(row) : null);
    String? error;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xffdce6f2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xffedf6ff),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xffdce6f2)),
                          ),
                          child: const Icon(
                            Icons.category_outlined,
                            size: 19,
                            color: Color(0xff146bb5),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                kind == 'cats'
                                    ? (isEdit
                                          ? 'Edit Category'
                                          : 'Add Category')
                                    : (isEdit
                                          ? 'Edit Subcategory'
                                          : 'Add Subcategory'),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xff393c50),
                                ),
                              ),
                              Text(
                                kind == 'cats'
                                    ? 'Organize items under a category'
                                    : 'Group items under a parent category',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xff797f95),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: Color(0xffdce6f2)),
                    ),
                    _field('Name *', nameCtrl),
                    _field('Code', codeCtrl),
                    if (kind == 'subs') ...[
                      const Padding(
                        padding: EdgeInsets.only(bottom: 6),
                        child: Text(
                          'Parent Category *',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: parentId,
                        isDense: true,
                        decoration: _boxDeco(),
                        items: [
                          for (final c in _categories)
                            DropdownMenuItem(value: c.id, child: Text(c.name)),
                        ],
                        onChanged: (v) => setSheet(() => parentId = v),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _field('Description', descCtrl, lines: 2),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text(
                        'Category Image (optional)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xfff7faff),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xffdce6f2)),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 56,
                            height: 56,
                            child: PosImageView(
                              source: imageCtrl.text.trim(),
                              borderRadius: BorderRadius.circular(10),
                              fallback: _folderThumb(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final path =
                                        await PosImageHelper.pickImageWithSheet(
                                          ctx,
                                          hasExisting: imageCtrl.text
                                              .trim()
                                              .isNotEmpty,
                                        );
                                    if (path != null) {
                                      setSheet(() => imageCtrl.text = path);
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.add_a_photo_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    imageCtrl.text.trim().isEmpty
                                        ? 'Camera / Gallery'
                                        : 'Change Photo',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xff146bb5),
                                    backgroundColor: Colors.white,
                                    side: const BorderSide(
                                      color: Color(0xffdce6f2),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                                if (imageCtrl.text.trim().isNotEmpty)
                                  TextButton(
                                    onPressed: () =>
                                        setSheet(() => imageCtrl.text = ''),
                                    child: const Text(
                                      'Remove',
                                      style: TextStyle(
                                        color: Color(0xffed1539),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (error != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xffffebee),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(
                              0xffed1539,
                            ).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          error!,
                          style: const TextStyle(
                            color: Color(0xffed1539),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xff393c50),
                              minimumSize: const Size.fromHeight(48),
                              side: const BorderSide(color: Color(0xffdce6f2)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () {
                              final name = nameCtrl.text.trim();
                              if (name.isEmpty) {
                                setSheet(() => error = 'Name is required');
                                return;
                              }
                              if (kind == 'subs' && parentId == null) {
                                setSheet(
                                  () =>
                                      error = 'Please select a parent category',
                                );
                                return;
                              }
                              final values = (
                                name: name,
                                code: codeCtrl.text.trim(),
                                desc: descCtrl.text.trim(),
                                image: imageCtrl.text.trim(),
                              );
                              setState(() {
                                if (kind == 'cats') {
                                  PosCategoryNode target;
                                  if (isEdit) {
                                    target = row as PosCategoryNode;
                                  } else {
                                    target = PosCategoryNode(
                                      id: 'cat${DateTime.now().millisecondsSinceEpoch}',
                                      name: '',
                                    );
                                    _categories.insert(0, target);
                                  }
                                  target.name = values.name;
                                  target.code = values.code;
                                  target.description = values.desc;
                                  target.imageUrl = values.image;
                                  PosDataService.instance.saveCategory({
                                    'id': target.id,
                                    'name': target.name,
                                    'code': target.code,
                                    'description': target.description,
                                    'image': target.imageUrl,
                                  });
                                } else {
                                  final targetParent = _categories.firstWhere(
                                    (c) => c.id == parentId,
                                  );
                                  PosSubCategory target;
                                  if (isEdit) {
                                    target = row as PosSubCategory;
                                    final oldParent = _parentOf(target);
                                    if (oldParent != targetParent.id) {
                                      final old = _categories.firstWhere(
                                        (c) => c.id == oldParent,
                                      );
                                      old.subCategories.remove(target);
                                      targetParent.subCategories.add(target);
                                    }
                                  } else {
                                    target = PosSubCategory(
                                      id: 'sub${DateTime.now().millisecondsSinceEpoch}',
                                      name: '',
                                    );
                                    targetParent.subCategories.add(target);
                                  }
                                  target.name = values.name;
                                  target.code = values.code;
                                  target.description = values.desc;
                                  target.imageUrl = values.image;
                                  PosDataService.instance.saveCategory({
                                    'id': target.id,
                                    'parentId': targetParent.id,
                                    'name': target.name,
                                    'code': target.code,
                                    'description': target.description,
                                    'image': target.imageUrl,
                                  });
                                }
                              });
                              Navigator.pop(ctx);
                              _toast(
                                kind == 'cats'
                                    ? 'Category saved'
                                    : 'Subcategory saved',
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xff146bb5),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Save',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String? _parentOf(PosSubCategory s) {
    for (final c in _categories) {
      if (c.subCategories.any((x) => x.id == s.id)) return c.id;
    }
    return null;
  }

  Widget _field(String label, TextEditingController ctrl, {int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextField(controller: ctrl, maxLines: lines, decoration: _boxDeco()),
        ],
      ),
    );
  }

  void _deleteCategory(PosCategoryNode c) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Delete category?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Delete “${c.name}” and its ${c.subCategories.length} subcategories?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _categories.remove(c));
              PosDataService.instance.deleteCategory(c.id);
              _toast('Category deleted');
            },
            child: const Text('Delete', style: TextStyle(color: CatColors.red)),
          ),
        ],
      ),
    );
  }

  void _deleteSubcategory(PosCategoryNode parent, PosSubCategory s) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Delete subcategory?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        content: Text('Delete “${s.name}” from ${parent.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => parent.subCategories.remove(s));
              _toast('Subcategory deleted');
            },
            child: const Text('Delete', style: TextStyle(color: CatColors.red)),
          ),
        ],
      ),
    );
  }

  InputDecoration _boxDeco() {
    return InputDecoration(
      filled: true,
      fillColor: const Color(0xfff7faff),
      isDense: true,
      hintStyle: const TextStyle(color: Color(0xff797f95), fontSize: 13.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xffdce6f2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xffdce6f2)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xff146bb5), width: 1.5),
      ),
    );
  }
}

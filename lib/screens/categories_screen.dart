import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';

class CatColors {
  static const brand = Color(0xFF014582);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const green = Color(0xFF10B981);
  static const red = Color(0xFFEF4444);
  static const amber = Color(0xFFF59E0B);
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

final _categories = <PosCategoryNode>[
  PosCategoryNode(
    id: 'bev',
    name: 'Beverages',
    code: 'BEV',
    description: 'Soft drinks, water, tea and coffee',
    subCategories: [
      PosSubCategory(
        id: 'bev-hot',
        name: 'Hot Drinks',
        code: 'BEV-HOT',
        description: 'Tea, coffee and hot chocolate',
      ),
      PosSubCategory(
        id: 'bev-cold',
        name: 'Cold Drinks',
        code: 'BEV-COLD',
        description: 'Soft drinks, juices and water',
      ),
    ],
  ),
  PosCategoryNode(
    id: 'snk',
    name: 'Snacks',
    code: 'SNK',
    description: 'Chips, biscuits and confectionery',
    subCategories: [
      PosSubCategory(
        id: 'snk-chips',
        name: 'Chips & Crisps',
        code: 'SNK-CHIP',
        description: 'Packaged potato and corn chips',
      ),
      PosSubCategory(
        id: 'snk-bisc',
        name: 'Biscuits & Cookies',
        code: 'SNK-BISC',
        description: 'Sweet and savoury biscuits',
      ),
    ],
  ),
  PosCategoryNode(
    id: 'gro',
    name: 'Grocery',
    code: 'GRO',
    description: 'Everyday pantry staples',
    subCategories: [
      PosSubCategory(
        id: 'gro-sugar',
        name: 'Sugar & Salt',
        code: 'GRO-SUG',
        description: 'Sugar, salt and sweeteners',
      ),
      PosSubCategory(
        id: 'gro-oil',
        name: 'Cooking Oil & Ghee',
        code: 'GRO-OIL',
        description: 'Edible oils and clarified butter',
      ),
    ],
  ),
  PosCategoryNode(
    id: 'dairy',
    name: 'Dairy',
    code: 'DRY',
    description: 'Milk, eggs and dairy products',
    subCategories: [
      PosSubCategory(
        id: 'dairy-milk',
        name: 'Milk',
        code: 'DRY-MILK',
        description: 'Fresh and packaged milk',
      ),
      PosSubCategory(
        id: 'dairy-eggs',
        name: 'Eggs',
        code: 'DRY-EGG',
        description: 'Farm eggs by tray or dozen',
      ),
    ],
  ),
  PosCategoryNode(
    id: 'pers',
    name: 'Personal Care',
    code: 'PER',
    description: 'Soaps, shampoos and personal hygiene',
    subCategories: [],
  ),
  PosCategoryNode(
    id: 'elec',
    name: 'Electronics',
    code: 'ELC',
    description: 'Accessories and small electronics',
    subCategories: [],
  ),
];

class CategoriesScreen extends StatefulWidget {
  final bool embedded;
  const CategoriesScreen({super.key, this.embedded = true});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final _searchCtrl = TextEditingController();
  String _tab = 'cats'; // cats | subs

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final rows =
        await PosDataService.instance.loadCategories(forceRefresh: true);
    if (!mounted || rows.isEmpty) return;
    setState(() {
      _categories
        ..clear()
        ..addAll(rows.map((c) {
          final subs = c['subCategories'] ?? c['children'];
          return PosCategoryNode(
            id: (c['id'] ?? c['_id'] ?? '').toString(),
            name: (c['name'] ?? 'Category').toString(),
            code: (c['code'] ?? '').toString(),
            description: (c['description'] ?? '').toString(),
            subCategories: subs is List
                ? subs
                    .whereType<Map>()
                    .map((s) => PosSubCategory(
                          id: (s['id'] ?? s['_id'] ?? '').toString(),
                          name: (s['name'] ?? '').toString(),
                          code: (s['code'] ?? '').toString(),
                          description: (s['description'] ?? '').toString(),
                        ))
                    .toList()
                : [],
          );
        }));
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

  @override
  Widget build(BuildContext context) {
    final body = _wide ? _tabletBody() : _mobileBody();
    if (widget.embedded) {
      return ColoredBox(color: CatColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: CatColors.bg,
      appBar: AppBar(
        backgroundColor: CatColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Categories'),
      ),
      body: body,
    );
  }
  Widget _tabletBody() {
    return Column(
      children: [
        _toolbar(),
        Expanded(child: _list()),
      ],
    );
  }
  Widget _mobileBody() {
    return Column(
      children: [
        _toolbar(),
        Expanded(child: _list()),
      ],
    );
  }
  Widget _toolbar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Categories',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: CatColors.ink,
                  ),
                ),
              ),
              SizedBox(
                height: 38,
                child: ElevatedButton.icon(
                  onPressed: () => _openCategoryForm(_tab, null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(
                    _tab == 'cats' ? 'Add Category' : 'Add Subcategory',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CatColors.brand,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: CatColors.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(child: _tabBtn('Categories', 'cats')),
                Expanded(child: _tabBtn('Subcategories', 'subs')),
              ],
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            decoration: _fieldDeco(
              hint: _tab == 'cats'
                  ? 'Search category name, code, description...'
                  : 'Search subcategory name, code, parent...',
              icon: Icons.search_rounded,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
    );
  }

  Widget _tabBtn(String label, String value) {
    final active = _tab == value;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() => _tab = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? CatColors.brand : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : CatColors.muted,
          ),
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
      return ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) => _categoryTile(rows[i]),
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
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) => _subcategoryTile(rows[i].$1, rows[i].$2),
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
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _tab = 'subs'),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: CatColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: CatColors.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _categoryThumb(c.name, c.imageUrl),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: CatColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _countBadge('${c.subCategories.length} subcategories'),
                    ],
                  ),
                  if (c.code.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      c.code,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: CatColors.muted,
                      ),
                    ),
                  ],
                  if (c.description.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      c.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: CatColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              children: [
                _iconBtn(
                  Icons.edit_outlined,
                  () => _openCategoryForm('cats', c),
                  CatColors.ink,
                ),
                _iconBtn(
                  Icons.delete_outline_rounded,
                  () => _deleteCategory(c),
                  CatColors.red,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _subcategoryTile(PosCategoryNode parent, PosSubCategory s) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _openCategoryForm('subs', s, parent: parent),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: CatColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: CatColors.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _categoryThumb(s.name, s.imageUrl),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: CatColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (s.code.isNotEmpty)
                        Text(
                          s.code,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: CatColors.muted,
                          ),
                        ),
                      if (s.code.isNotEmpty)
                        const Text(
                          ' · ',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: CatColors.muted,
                          ),
                        ),
                      Text(
                        'Parent: ${parent.name}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: CatColors.muted,
                        ),
                      ),
                    ],
                  ),
                  if (s.description.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      s.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: CatColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              children: [
                _iconBtn(
                  Icons.edit_outlined,
                  () => _openCategoryForm('subs', s, parent: parent),
                  CatColors.ink,
                ),
                _iconBtn(
                  Icons.delete_outline_rounded,
                  () => _deleteSubcategory(parent, s),
                  CatColors.red,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _categoryThumb(String name, String url) {
    if (url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          url,
          width: 46,
          height: 46,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _folderThumb(name),
        ),
      );
    }
    return _folderThumb(name);
  }

  Widget _folderThumb(String name) {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CatColors.amber.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.folder_rounded, color: CatColors.amber, size: 26),
    );
  }

  Widget _countBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: CatColors.brand.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: CatColors.brand,
        ),
      ),
    );
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap, Color color) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 34,
        height: 34,
        child: Icon(icon, size: 18, color: color),
      ),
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
                          color: CatColors.line,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      kind == 'cats'
                          ? (isEdit ? 'Edit Category' : 'Add Category')
                          : (isEdit ? 'Edit Subcategory' : 'Add Subcategory'),
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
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
                    _field('Image URL (optional)', imageCtrl),
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        error!,
                        style: const TextStyle(
                          color: CatColors.red,
                          fontSize: 12.5,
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
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Cancel'),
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
                              backgroundColor: CatColors.brand,
                              foregroundColor: Colors.white,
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
      fillColor: CatColors.bg,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CatColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CatColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CatColors.brand),
      ),
    );
  }

  InputDecoration _fieldDeco({required String hint, IconData? icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: CatColors.muted),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 20, color: CatColors.muted),
      filled: true,
      fillColor: CatColors.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CatColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CatColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CatColors.brand),
      ),
    );
  }
}

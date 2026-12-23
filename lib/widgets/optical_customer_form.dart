import 'package:flutter/material.dart';

/// Optical Rx / frame / contact-lens fields matching desktop `OpticalProfile.formHtml`.
class OpticalCustomerForm extends StatefulWidget {
  final Map<String, dynamic>? initial;
  const OpticalCustomerForm({super.key, this.initial});

  @override
  State<OpticalCustomerForm> createState() => OpticalCustomerFormState();
}

class OpticalCustomerFormState extends State<OpticalCustomerForm> {
  late final Map<String, TextEditingController> _c;

  @override
  void initState() {
    super.initState();
    final p = _normalize(widget.initial);
    final g = p['glasses'] as Map<String, dynamic>;
    final cl = p['contactLenses'] as Map<String, dynamic>;
    final god = g['od'] as Map<String, dynamic>;
    final gos = g['os'] as Map<String, dynamic>;
    final cod = cl['od'] as Map<String, dynamic>;
    final cos = cl['os'] as Map<String, dynamic>;
    _c = {
      'dob': TextEditingController(text: p['dateOfBirth'] as String),
      'exam': TextEditingController(text: p['lastEyeExamDate'] as String),
      'nextExam': TextEditingController(text: p['nextEyeExamDate'] as String),
      'pd': TextEditingController(text: p['pd'] as String),
      'doctor': TextEditingController(text: p['doctorName'] as String),
      'clinic': TextEditingController(text: p['clinicName'] as String),
      'gOdSph': TextEditingController(text: god['sph'] as String),
      'gOdCyl': TextEditingController(text: god['cyl'] as String),
      'gOdAxis': TextEditingController(text: god['axis'] as String),
      'gOdAdd': TextEditingController(text: god['add'] as String),
      'gOdPd': TextEditingController(text: god['pd'] as String),
      'gOsSph': TextEditingController(text: gos['sph'] as String),
      'gOsCyl': TextEditingController(text: gos['cyl'] as String),
      'gOsAxis': TextEditingController(text: gos['axis'] as String),
      'gOsAdd': TextEditingController(text: gos['add'] as String),
      'gOsPd': TextEditingController(text: gos['pd'] as String),
      'lensType': TextEditingController(text: g['lensType'] as String),
      'lensMaterial': TextEditingController(text: g['lensMaterial'] as String),
      'coating': TextEditingController(text: g['coating'] as String),
      'frameBrand': TextEditingController(text: g['frameBrand'] as String),
      'frameModel': TextEditingController(text: g['frameModel'] as String),
      'frameColor': TextEditingController(text: g['frameColor'] as String),
      'frameSize': TextEditingController(text: g['frameSize'] as String),
      'frameMaterial': TextEditingController(text: g['frameMaterial'] as String),
      'cOdSph': TextEditingController(text: cod['sph'] as String),
      'cOdCyl': TextEditingController(text: cod['cyl'] as String),
      'cOdAxis': TextEditingController(text: cod['axis'] as String),
      'cOdAdd': TextEditingController(text: cod['add'] as String),
      'cOdBc': TextEditingController(text: cod['bc'] as String),
      'cOdDia': TextEditingController(text: cod['dia'] as String),
      'cOsSph': TextEditingController(text: cos['sph'] as String),
      'cOsCyl': TextEditingController(text: cos['cyl'] as String),
      'cOsAxis': TextEditingController(text: cos['axis'] as String),
      'cOsAdd': TextEditingController(text: cos['add'] as String),
      'cOsBc': TextEditingController(text: cos['bc'] as String),
      'cOsDia': TextEditingController(text: cos['dia'] as String),
      'clBrand': TextEditingController(text: cl['brand'] as String),
      'clRepl': TextEditingController(text: cl['replacement'] as String),
      'clWear': TextEditingController(text: cl['wearSchedule'] as String),
      'clSolution': TextEditingController(text: cl['solution'] as String),
      'notes': TextEditingController(text: p['notes'] as String),
    };
  }

  @override
  void dispose() {
    for (final ctrl in _c.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> toProfile() {
    String v(String key) => _c[key]!.text.trim();
    Map<String, String> glassesEye(String prefix) => {
          'sph': v('${prefix}Sph'),
          'cyl': v('${prefix}Cyl'),
          'axis': v('${prefix}Axis'),
          'add': v('${prefix}Add'),
          'pd': v('${prefix}Pd'),
          'bc': '',
          'dia': '',
          'va': '',
        };
    Map<String, String> contactEye(String prefix) => {
          'sph': v('${prefix}Sph'),
          'cyl': v('${prefix}Cyl'),
          'axis': v('${prefix}Axis'),
          'add': v('${prefix}Add'),
          'pd': '',
          'bc': v('${prefix}Bc'),
          'dia': v('${prefix}Dia'),
          'va': '',
        };
    return {
      'dateOfBirth': v('dob'),
      'lastEyeExamDate': v('exam'),
      'nextEyeExamDate': v('nextExam'),
      'doctorName': v('doctor'),
      'clinicName': v('clinic'),
      'pd': v('pd'),
      'notes': v('notes'),
      'glasses': {
        'od': glassesEye('gOd'),
        'os': glassesEye('gOs'),
        'lensType': v('lensType'),
        'lensMaterial': v('lensMaterial'),
        'coating': v('coating'),
        'frameBrand': v('frameBrand'),
        'frameModel': v('frameModel'),
        'frameColor': v('frameColor'),
        'frameSize': v('frameSize'),
        'frameMaterial': v('frameMaterial'),
      },
      'contactLenses': {
        'od': contactEye('cOd'),
        'os': contactEye('cOs'),
        'brand': v('clBrand'),
        'replacement': v('clRepl'),
        'wearSchedule': v('clWear'),
        'solution': v('clSolution'),
      },
      'history': const [],
    };
  }

  static Map<String, dynamic> _normalize(Map<String, dynamic>? raw) {
    Map<String, dynamic> eye(dynamic src) {
      final m = src is Map ? Map<String, dynamic>.from(src) : <String, dynamic>{};
      String s(String k) => (m[k] ?? '').toString();
      return {
        'sph': s('sph'),
        'cyl': s('cyl'),
        'axis': s('axis'),
        'add': s('add'),
        'va': s('va'),
        'pd': s('pd'),
        'bc': s('bc'),
        'dia': s('dia'),
      };
    }

    final src = raw ?? const <String, dynamic>{};
    final g = src['glasses'] is Map
        ? Map<String, dynamic>.from(src['glasses'] as Map)
        : <String, dynamic>{};
    final cl = src['contactLenses'] is Map
        ? Map<String, dynamic>.from(src['contactLenses'] as Map)
        : <String, dynamic>{};
    return {
      'dateOfBirth': (src['dateOfBirth'] ?? '').toString(),
      'lastEyeExamDate': (src['lastEyeExamDate'] ?? '').toString(),
      'nextEyeExamDate': (src['nextEyeExamDate'] ?? '').toString(),
      'doctorName': (src['doctorName'] ?? '').toString(),
      'clinicName': (src['clinicName'] ?? '').toString(),
      'pd': (src['pd'] ?? '').toString(),
      'notes': (src['notes'] ?? '').toString(),
      'glasses': {
        'od': eye(g['od']),
        'os': eye(g['os']),
        'lensType': (g['lensType'] ?? '').toString(),
        'lensMaterial': (g['lensMaterial'] ?? '').toString(),
        'coating': (g['coating'] ?? '').toString(),
        'frameBrand': (g['frameBrand'] ?? '').toString(),
        'frameModel': (g['frameModel'] ?? '').toString(),
        'frameColor': (g['frameColor'] ?? '').toString(),
        'frameSize': (g['frameSize'] ?? '').toString(),
        'frameMaterial': (g['frameMaterial'] ?? '').toString(),
      },
      'contactLenses': {
        'od': eye(cl['od']),
        'os': eye(cl['os']),
        'brand': (cl['brand'] ?? '').toString(),
        'replacement': (cl['replacement'] ?? '').toString(),
        'wearSchedule': (cl['wearSchedule'] ?? '').toString(),
        'solution': (cl['solution'] ?? '').toString(),
      },
    };
  }

  static String summary(Map<String, dynamic>? raw) {
    final p = _normalize(raw);
    final g = p['glasses'] as Map<String, dynamic>;
    final cl = p['contactLenses'] as Map<String, dynamic>;
    final od = g['od'] as Map<String, dynamic>;
    final os = g['os'] as Map<String, dynamic>;
    final parts = <String>[];
    if ((od['sph'] as String).isNotEmpty || (os['sph'] as String).isNotEmpty) {
      parts.add(
        'Glasses OD ${(od['sph'] as String).isEmpty ? '—' : od['sph']} / OS ${(os['sph'] as String).isEmpty ? '—' : os['sph']}',
      );
    }
    final frame = [
      (g['frameBrand'] ?? '').toString(),
      (g['frameModel'] ?? '').toString(),
    ].where((v) => v.isNotEmpty).join(' ');
    if (frame.isNotEmpty) parts.add(frame);
    final clOd = (cl['od'] as Map<String, dynamic>)['sph'] as String;
    final clOs = (cl['os'] as Map<String, dynamic>)['sph'] as String;
    if (clOd.isNotEmpty ||
        clOs.isNotEmpty ||
        (cl['brand'] as String).isNotEmpty) {
      parts.add(
        'CL ${(cl['brand'] as String)} OD ${clOd.isEmpty ? '—' : clOd} / OS ${clOs.isEmpty ? '—' : clOs}'
            .trim(),
      );
    }
    if ((p['lastEyeExamDate'] as String).isNotEmpty) {
      parts.add('Exam ${p['lastEyeExamDate']}');
    }
    return parts.join(' · ');
  }

  Widget _field(String label, String key, {int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          TextField(
            controller: _c[key],
            maxLines: lines,
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFFF7F7F8),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFEAEAEE)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFEAEAEE)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rxRow(String title, String prefix, {required bool contacts}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFEAEAEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _field('SPH', '${prefix}Sph')),
              const SizedBox(width: 8),
              Expanded(child: _field('CYL', '${prefix}Cyl')),
              const SizedBox(width: 8),
              Expanded(child: _field('AXIS', '${prefix}Axis')),
            ],
          ),
          Row(
            children: [
              Expanded(child: _field('ADD', '${prefix}Add')),
              const SizedBox(width: 8),
              Expanded(
                child: _field(
                  contacts ? 'BC' : 'PD',
                  contacts ? '${prefix}Bc' : '${prefix}Pd',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: contacts
                    ? _field('DIA', '${prefix}Dia')
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 10, top: 4),
          child: Text(
            'Prescription, frame and contact-lens details. These show when the customer is searched.',
            style: TextStyle(fontSize: 12, color: Color(0xFF8E8E93)),
          ),
        ),
        Row(
          children: [
            Expanded(child: _field('Date of birth', 'dob')),
            const SizedBox(width: 8),
            Expanded(child: _field('Last eye exam', 'exam')),
          ],
        ),
        Row(
          children: [
            Expanded(child: _field('Next eye exam', 'nextExam')),
            const SizedBox(width: 8),
            Expanded(child: _field('PD (mm)', 'pd')),
          ],
        ),
        Row(
          children: [
            Expanded(child: _field('Doctor / optometrist', 'doctor')),
            const SizedBox(width: 8),
            Expanded(child: _field('Clinic', 'clinic')),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 8, top: 4),
          child: Text(
            'Frame / glasses',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ),
        _rxRow('Right eye (OD)', 'gOd', contacts: false),
        _rxRow('Left eye (OS)', 'gOs', contacts: false),
        Row(
          children: [
            Expanded(child: _field('Lens type', 'lensType')),
            const SizedBox(width: 8),
            Expanded(child: _field('Lens material', 'lensMaterial')),
          ],
        ),
        Row(
          children: [
            Expanded(child: _field('Coating', 'coating')),
            const SizedBox(width: 8),
            Expanded(child: _field('Frame brand', 'frameBrand')),
          ],
        ),
        Row(
          children: [
            Expanded(child: _field('Frame model', 'frameModel')),
            const SizedBox(width: 8),
            Expanded(child: _field('Frame color', 'frameColor')),
          ],
        ),
        Row(
          children: [
            Expanded(child: _field('Frame size', 'frameSize')),
            const SizedBox(width: 8),
            Expanded(child: _field('Frame material', 'frameMaterial')),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 8, top: 4),
          child: Text(
            'Contact lenses',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ),
        _rxRow('Right eye (OD)', 'cOd', contacts: true),
        _rxRow('Left eye (OS)', 'cOs', contacts: true),
        Row(
          children: [
            Expanded(child: _field('Contact lens brand', 'clBrand')),
            const SizedBox(width: 8),
            Expanded(child: _field('Replacement', 'clRepl')),
          ],
        ),
        Row(
          children: [
            Expanded(child: _field('Wear schedule', 'clWear')),
            const SizedBox(width: 8),
            Expanded(child: _field('Solution', 'clSolution')),
          ],
        ),
        _field('Optical notes', 'notes', lines: 2),
      ],
    );
  }
}

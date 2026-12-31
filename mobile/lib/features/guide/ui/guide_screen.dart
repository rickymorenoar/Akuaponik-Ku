import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../theme/app_tokens.dart';

class _MaterialItem {
  const _MaterialItem(this.name, [this.note]);

  final String name;
  final String? note;
}

class _MaterialGroup {
  const _MaterialGroup(this.title, this.items);

  final String title;
  final List<_MaterialItem> items;
}

class GuideScreen extends StatefulWidget {
  const GuideScreen({super.key});

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  final Set<int> _expandedSections = {0};

  static const _materialGroups = [
    _MaterialGroup('Daya', [
      _MaterialItem('Panel surya'),
      _MaterialItem('SCC'),
      _MaterialItem('Baterai', '12V'),
      _MaterialItem('Step-down', '5V'),
      _MaterialItem('Sekring'),
      _MaterialItem('Saklar'),
    ]),
    _MaterialGroup('Kendali', [
      _MaterialItem('ESP32'),
      _MaterialItem('Relay', '2 channel'),
      _MaterialItem('LCD 16x2 I2C'),
      _MaterialItem('Level shifter'),
      _MaterialItem('RTC DS3231'),
      _MaterialItem('Box'),
      _MaterialItem('Cable gland'),
      _MaterialItem('Kabel'),
    ]),
    _MaterialGroup('Sensor', [
      _MaterialItem('DS18B20', 'dengan resistor 4,7 kOhm'),
      _MaterialItem('Float switch'),
      _MaterialItem('Turbidity sensor', 'dengan pembagi tegangan'),
      _MaterialItem('Limit switch', '2 buah'),
    ]),
    _MaterialGroup('Penggerak', [
      _MaterialItem('Pompa celup', '12V'),
      _MaterialItem('Aerator', '12V'),
      _MaterialItem('Servo'),
      _MaterialItem('Motor DC gear'),
      _MaterialItem('Driver motor'),
    ]),
    _MaterialGroup('Wadah dan tanaman', [
      _MaterialItem('Wadah ikan', 'minimal sekitar 100 liter'),
      _MaterialItem('Wadah tanaman'),
      _MaterialItem('Selang'),
      _MaterialItem('Saringan'),
      _MaterialItem('Media biofilter'),
      _MaterialItem('Netpot'),
      _MaterialItem('Media tanam'),
      _MaterialItem('Bibit'),
      _MaterialItem('Pakan'),
    ]),
  ];

  static const _assemblySteps = [
    'Susun wadah: ikan di bawah, tanaman di atas, saringan di samping.',
    'Pasang pompa, selang, saringan, dan biofilter, lalu cek bocor tanpa listrik.',
    'Pasang pembersih saringan, limit switch, dan wadah pakan dengan servo.',
    'Setel step-down ke 5V sebelum disambung ke komponen.',
    'Rangkai elektronik di dalam box di atas permukaan air, sekring di kabel positif dekat baterai, semua ground disatukan.',
    'Tes satu per satu sebelum ikan dimasukkan.',
    'Jalankan beberapa minggu supaya bakteri biofilter tumbuh, tambah ikan sedikit demi sedikit.',
  ];

  static const _usageSteps = [
    'Nyalakan alat.',
    'Atur Wi-Fi lewat portal ESP32.',
    'Tambah alat di aplikasi dengan kode pairing.',
    'Atur jadwal pakan dan batas sensor.',
    'Cek log setiap hari.',
    'Bersihkan sensor serta cek sekring dan kabel secara berkala.',
  ];

  void _toggleSection(int index) {
    setState(() {
      if (_expandedSections.contains(index)) {
        _expandedSections.remove(index);
      } else {
        _expandedSections.add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panduan'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          _CollapsibleSection(
            title: 'Alat dan bahan',
            isExpanded: _expandedSections.contains(0),
            onToggle: () => _toggleSection(0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int g = 0; g < _materialGroups.length; g++) ...[
                  Text(
                    _materialGroups[g].title,
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.current,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (
                    int i = 0;
                    i < _materialGroups[g].items.length;
                    i++
                  ) ...[
                    _MaterialRow(item: _materialGroups[g].items[i]),
                    if (i < _materialGroups[g].items.length - 1)
                      const SizedBox(height: AppSpacing.md),
                  ],
                  if (g < _materialGroups.length - 1) ...[
                    const SizedBox(height: AppSpacing.lg),
                    const Divider(),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _CollapsibleSection(
            title: 'Cara rakit',
            isExpanded: _expandedSections.contains(1),
            onToggle: () => _toggleSection(1),
            child: _NumberedStepList(steps: _assemblySteps),
          ),
          const SizedBox(height: AppSpacing.md),
          _CollapsibleSection(
            title: 'Cara pakai',
            isExpanded: _expandedSections.contains(2),
            onToggle: () => _toggleSection(2),
            child: _NumberedStepList(steps: _usageSteps),
          ),
        ],
      ),
    );
  }
}

class _CollapsibleSection extends StatelessWidget {
  const _CollapsibleSection({
    required this.title,
    required this.isExpanded,
    required this.onToggle,
    required this.child,
  });

  final String title;
  final bool isExpanded;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.shallow,
        borderRadius: BorderRadius.circular(AppRadius.panel),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(AppRadius.panel),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: AppTextStyles.sectionTitle,
                        textAlign: TextAlign.left,
                      ),
                    ),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeInOut,
                      child: const Icon(
                        Symbols.keyboard_arrow_down,
                        color: AppColors.current,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: child,
              ),
            ),
            crossFadeState: isExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 220),
            sizeCurve: Curves.easeInOut,
          ),
        ],
      ),
    );
  }
}

class _MaterialRow extends StatelessWidget {
  const _MaterialRow({required this.item});

  final _MaterialItem item;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.name,
          style: AppTextStyles.body,
          textAlign: TextAlign.left,
        ),
        if (item.note != null) ...[
          const SizedBox(height: 2),
          Text(
            item.note!,
            style: AppTextStyles.caption,
            textAlign: TextAlign.left,
          ),
        ],
      ],
    );
  }
}

class _NumberedStepList extends StatelessWidget {
  const _NumberedStepList({required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < steps.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                child: Text(
                  '${i + 1}.',
                  style: AppTextStyles.tabularValue.copyWith(
                    color: AppColors.current,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  steps[i],
                  style: AppTextStyles.body,
                  textAlign: TextAlign.left,
                ),
              ),
            ],
          ),
          if (i < steps.length - 1) const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

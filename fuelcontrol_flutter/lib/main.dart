import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FuelControlApp());
}

class FuelControlApp extends StatelessWidget {
  const FuelControlApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF16845B);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FuelControl',
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: green),
        scaffoldBackgroundColor: const Color(0xFFF5F7F6),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF5F7F6),
          foregroundColor: Color(0xFF17231E),
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: const HomePage(),
    );
  }
}

class FuelEntry {
  FuelEntry({
    required this.date,
    required this.liters,
    required this.pricePerLiter,
    required this.odometer,
    required this.station,
  });

  final DateTime date;
  final double liters;
  final double pricePerLiter;
  final double odometer;
  final String station;

  double get total => liters * pricePerLiter;

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'liters': liters,
        'pricePerLiter': pricePerLiter,
        'odometer': odometer,
        'station': station,
      };

  factory FuelEntry.fromJson(Map<String, dynamic> json) => FuelEntry(
        date: DateTime.parse(json['date'] as String),
        liters: (json['liters'] as num).toDouble(),
        pricePerLiter: (json['pricePerLiter'] as num).toDouble(),
        odometer: (json['odometer'] as num).toDouble(),
        station: json['station'] as String? ?? '',
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final List<FuelEntry> _entries = [];
  final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');
  final _dateFormat = DateFormat('dd/MM/yyyy');
  String _vehicle = 'Meu veículo';
  bool _loading = true;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('fuel_entries');
    final savedVehicle = prefs.getString('vehicle_name');
    if (raw != null) {
      final list = jsonDecode(raw) as List<dynamic>;
      _entries.addAll(list.map((item) =>
          FuelEntry.fromJson(item as Map<String, dynamic>)));
      _entries.sort((a, b) => b.date.compareTo(a.date));
    }
    if (!mounted) return;
    setState(() {
      _vehicle = savedVehicle ?? 'Meu veículo';
      _loading = false;
    });
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'fuel_entries',
      jsonEncode(_entries.map((entry) => entry.toJson()).toList()),
    );
    await prefs.setString('vehicle_name', _vehicle);
  }

  double get _totalSpent => _entries.fold(0, (sum, e) => sum + e.total);
  double get _totalLiters => _entries.fold(0, (sum, e) => sum + e.liters);

  double? get _averageConsumption {
    final valid = _entries.where((e) => e.odometer > 0).toList()
      ..sort((a, b) => a.odometer.compareTo(b.odometer));
    if (valid.length < 2) return null;
    final distance = valid.last.odometer - valid.first.odometer;
    final liters = valid.skip(1).fold<double>(0, (sum, e) => sum + e.liters);
    if (distance <= 0 || liters <= 0) return null;
    return distance / liters;
  }

  Future<void> _addEntry() async {
    final result = await showModalBottomSheet<FuelEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddFuelSheet(),
    );
    if (result == null) return;
    setState(() {
      _entries.insert(0, result);
      _entries.sort((a, b) => b.date.compareTo(a.date));
    });
    await _saveData();
  }

  Future<void> _deleteEntry(FuelEntry entry) async {
    setState(() => _entries.remove(entry));
    await _saveData();
  }

  Future<void> _editVehicle() async {
    final controller = TextEditingController(text: _vehicle);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Meu veículo'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nome ou modelo do veículo',
            hintText: 'Ex.: Honda Civic',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );
    if (value != null && value.isNotEmpty) {
      setState(() => _vehicle = value);
      await _saveData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _dashboard(),
      _history(),
      _vehiclePage(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF16845B),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.local_gas_station,
                  color: Colors.white, size: 22),
            ),
            const SizedBox(width: 10),
            const Text('FuelControl',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(child: pages[_tab]),
      floatingActionButton: _tab == 0 || _tab == 1
          ? FloatingActionButton.extended(
              onPressed: _addEntry,
              backgroundColor: const Color(0xFF16845B),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Abastecer'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Início'),
          NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long),
              label: 'Histórico'),
          NavigationDestination(
              icon: Icon(Icons.directions_car_outlined),
              selectedIcon: Icon(Icons.directions_car),
              label: 'Veículo'),
        ],
      ),
    );
  }

  Widget _dashboard() {
    final recent = _entries.take(3).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      children: [
        Text('Olá! 👋',
            style: TextStyle(color: Colors.grey.shade700, fontSize: 15)),
        const SizedBox(height: 4),
        Text(_vehicle,
            style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF16845B), Color(0xFF0D6042)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('TOTAL GASTO COM COMBUSTÍVEL',
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1)),
              const SizedBox(height: 8),
              Text(_currency.format(_totalSpent),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 18),
              Row(
                children: [
                  _heroMetric('Litros abastecidos',
                      '${_totalLiters.toStringAsFixed(1)} L'),
                  const SizedBox(width: 28),
                  _heroMetric('Abastecimentos', '${_entries.length}'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _statCard(
                icon: Icons.speed,
                title: 'Consumo médio',
                value: _averageConsumption == null
                    ? '-- km/L'
                    : '${_averageConsumption!.toStringAsFixed(1)} km/L',
                color: const Color(0xFF2876C7),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statCard(
                icon: Icons.payments_outlined,
                title: 'Preço médio/L',
                value: _totalLiters == 0
                    ? _currency.format(0)
                    : _currency.format(_totalSpent / _totalLiters),
                color: const Color(0xFFB87918),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Abastecimentos recentes',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            TextButton(
              onPressed: () => setState(() => _tab = 1),
              child: const Text('Ver todos'),
            ),
          ],
        ),
        if (recent.isEmpty)
          _emptyState()
        else
          ...recent.map(_entryTile),
      ],
    );
  }

  Widget _heroMetric(String title, String value) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(title,
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ],
        ),
      );

  Widget _statCard({
    required IconData icon,
    required String title,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 12),
          Text(title,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
          const SizedBox(height: 5),
          Text(value,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 17)),
        ],
      ),
    );
  }

  Widget _history() {
    return _entries.isEmpty
        ? ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text('Histórico',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
              const SizedBox(height: 28),
              _emptyState(),
            ],
          )
        : ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
            children: [
              const Text('Histórico',
                  style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('${_entries.length} abastecimento(s) registrado(s)',
                  style: TextStyle(color: Colors.grey.shade600)),
              const SizedBox(height: 16),
              ..._entries.map(_entryTile),
            ],
          );
  }

  Widget _entryTile(FuelEntry entry) {
    return Dismissible(
      key: ValueKey('${entry.date.microsecondsSinceEpoch}-${entry.total}'),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: Colors.red.shade100,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.red),
      ),
      onDismissed: (_) => _deleteEntry(entry),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xFFE7F4EE),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.local_gas_station,
                  color: Color(0xFF16845B)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.station.isEmpty ? 'Abastecimento' : entry.station,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    '${_dateFormat.format(entry.date)} • ${entry.liters.toStringAsFixed(2)} L',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                ],
              ),
            ),
            Text(_currency.format(entry.total),
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() => Container(
        padding: const EdgeInsets.all(26),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            const Icon(Icons.local_gas_station_outlined,
                size: 42, color: Color(0xFF16845B)),
            const SizedBox(height: 12),
            const Text('Nenhum abastecimento ainda',
                style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('Toque em “Abastecer” para registrar o primeiro.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );

  Widget _vehiclePage() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Meu veículo',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: const BoxDecoration(
                  color: Color(0xFFE7F4EE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.directions_car,
                    size: 38, color: Color(0xFF16845B)),
              ),
              const SizedBox(height: 12),
              Text(_vehicle,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text('Acompanhe os gastos e o consumo',
                  style: TextStyle(color: Colors.grey.shade600)),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: _editVehicle,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar veículo'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text('Sobre o aplicativo',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(
          'O FuelControl ajuda você a registrar abastecimentos, acompanhar despesas e estimar o consumo médio do seu veículo. Seus dados ficam salvos neste aparelho.',
          style: TextStyle(color: Colors.grey.shade700, height: 1.5),
        ),
      ],
    );
  }
}

class AddFuelSheet extends StatefulWidget {
  const AddFuelSheet({super.key});

  @override
  State<AddFuelSheet> createState() => _AddFuelSheetState();
}

class _AddFuelSheetState extends State<AddFuelSheet> {
  final _formKey = GlobalKey<FormState>();
  final _liters = TextEditingController();
  final _price = TextEditingController();
  final _odometer = TextEditingController();
  final _station = TextEditingController();
  DateTime _date = DateTime.now();

  @override
  void dispose() {
    _liters.dispose();
    _price.dispose();
    _odometer.dispose();
    _station.dispose();
    super.dispose();
  }

  double _number(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.')) ?? 0;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      locale: const Locale('pt', 'BR'),
    );
    if (picked != null) setState(() => _date = picked);
  }

  String? _validateNumber(String? value, {bool allowZero = false}) {
    final number = _number(value ?? '');
    if (number < 0 || (!allowZero && number <= 0)) {
      return 'Informe um valor válido';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final total = _number(_liters.text) * _number(_price.text);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
        decoration: const BoxDecoration(
          color: Color(0xFFF5F7F6),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text('Novo abastecimento',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _station,
                  decoration: const InputDecoration(
                    labelText: 'Posto (opcional)',
                    prefixIcon: Icon(Icons.storefront_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _liters,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        validator: _validateNumber,
                        decoration: const InputDecoration(
                          labelText: 'Litros',
                          suffixText: 'L',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _price,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => setState(() {}),
                        validator: _validateNumber,
                        decoration: const InputDecoration(
                          labelText: 'Preço por litro',
                          prefixText: 'R\$ ',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _odometer,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  validator: (value) =>
                      value == null || value.isEmpty ? null : _validateNumber(value, allowZero: true),
                  decoration: const InputDecoration(
                    labelText: 'Hodômetro (opcional)',
                    prefixIcon: Icon(Icons.speed),
                    suffixText: 'km',
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_month),
                  label: Text('Data: ${DateFormat('dd/MM/yyyy').format(_date)}'),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7F4EE),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total do abastecimento',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$')
                            .format(total),
                        style: const TextStyle(
                            color: Color(0xFF16845B),
                            fontSize: 20,
                            fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF16845B),
                      padding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                    onPressed: () {
                      if (!_formKey.currentState!.validate()) return;
                      Navigator.pop(
                        context,
                        FuelEntry(
                          date: _date,
                          liters: _number(_liters.text),
                          pricePerLiter: _number(_price.text),
                          odometer: _number(_odometer.text),
                          station: _station.text.trim(),
                        ),
                      );
                    },
                    child: const Text('Salvar abastecimento'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

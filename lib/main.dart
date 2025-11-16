import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'dart:convert';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:excel/excel.dart' as excel_lib;

void main() {
  runApp(const FinanceTrackerApp());
}

class FinanceTrackerApp extends StatelessWidget {
  const FinanceTrackerApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Finance Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF2C3E50),
          elevation: 0,
          centerTitle: true,
        ),
        cardTheme: CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      home: const FinanceTrackerHome(),
    );
  }
}

class FinanceEntry {
  final String id;
  final double amount;
  final String description;
  final DateTime date;
  final bool isRevenue;

  FinanceEntry({
    required this.id,
    required this.amount,
    required this.description,
    required this.date,
    required this.isRevenue,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'amount': amount,
    'description': description,
    'date': date.toIso8601String(),
    'isRevenue': isRevenue,
  };

  factory FinanceEntry.fromJson(Map<String, dynamic> json) => FinanceEntry(
    id: json['id'],
    amount: json['amount'],
    description: json['description'],
    date: DateTime.parse(json['date']),
    isRevenue: json['isRevenue'],
  );
}

class FinanceTrackerHome extends StatefulWidget {
  const FinanceTrackerHome({Key? key}) : super(key: key);

  @override
  State<FinanceTrackerHome> createState() => _FinanceTrackerHomeState();
}

class _FinanceTrackerHomeState extends State<FinanceTrackerHome> {
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  List<FinanceEntry> _entries = [];
  bool _showRevenue = false;
  bool _showCost = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final String? entriesJson = prefs.getString('finance_entries');
    if (entriesJson != null) {
      final List<dynamic> decoded = json.decode(entriesJson);
      setState(() {
        _entries = decoded.map((e) => FinanceEntry.fromJson(e)).toList();
      });
    }
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = json.encode(_entries.map((e) => e.toJson()).toList());
    await prefs.setString('finance_entries', encoded);
  }

  void _addEntry(bool isRevenue) {
    if (_amountController.text.isEmpty || _descriptionController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill in all fields')),
      );
      return;
    }

    final entry = FinanceEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      amount: double.parse(_amountController.text),
      description: _descriptionController.text,
      date: _selectedDate,
      isRevenue: isRevenue,
    );

    setState(() {
      _entries.add(entry);
      _amountController.clear();
      _descriptionController.clear();
      _selectedDate = DateTime.now();
    });

    _saveData();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${isRevenue ? "Revenue" : "Cost"} added successfully'),
        backgroundColor: isRevenue ? Colors.green : Colors.red,
      ),
    );
  }

  void _deleteEntry(String id) {
    setState(() {
      _entries.removeWhere((entry) => entry.id == id);
    });
    _saveData();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Entry deleted')),
    );
  }

  double get totalRevenue =>
      _entries.where((e) => e.isRevenue).fold(0, (sum, e) => sum + e.amount);

  double get totalCost =>
      _entries.where((e) => !e.isRevenue).fold(0, (sum, e) => sum + e.amount);

  double get balance => totalRevenue - totalCost;

  List<FinanceEntry> get revenueEntries =>
      _entries.where((e) => e.isRevenue).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  List<FinanceEntry> get costEntries =>
      _entries.where((e) => !e.isRevenue).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _exportToPDF() async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return [
            pw.Header(
              level: 0,
              child: pw.Text('Finance Tracker Report',
                  style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
            ),
            pw.SizedBox(height: 20),
            pw.Text('Generated on: ${DateFormat('MMM dd, yyyy').format(DateTime.now())}'),
            pw.SizedBox(height: 20),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('Summary', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  pw.SizedBox(height: 10),
                  pw.Text('Total Revenue: \$${totalRevenue.toStringAsFixed(2)}'),
                  pw.Text('Total Cost: \$${totalCost.toStringAsFixed(2)}'),
                  pw.Text('Balance: \$${balance.toStringAsFixed(2)}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ),
            pw.SizedBox(height: 30),
            pw.Text('Revenue Entries', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 10),
            pw.Table.fromTextArray(
              headers: ['Date', 'Description', 'Amount'],
              data: revenueEntries.map((e) => [
                DateFormat('MMM dd, yyyy').format(e.date),
                e.description,
                '\$${e.amount.toStringAsFixed(2)}',
              ]).toList(),
            ),
            pw.SizedBox(height: 30),
            pw.Text('Cost Entries', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 10),
            pw.Table.fromTextArray(
              headers: ['Date', 'Description', 'Amount'],
              data: costEntries.map((e) => [
                DateFormat('MMM dd, yyyy').format(e.date),
                e.description,
                '\$${e.amount.toStringAsFixed(2)}',
              ]).toList(),
            ),
          ];
        },
      ),
    );

    try {
      final output = await getApplicationDocumentsDirectory();
      final file = File('${output.path}/finance_report_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await file.writeAsBytes(await pdf.save());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF exported to: ${file.path}')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error exporting PDF: $e')),
        );
      }
    }
  }

  Future<void> _exportToExcel() async {
    var excelFile = excel_lib.Excel.createExcel();
    excel_lib.Sheet sheetObject = excelFile['Finance Report'];

    sheetObject.appendRow([
      excel_lib.TextCellValue('Finance Tracker Report'),
    ]);
    sheetObject.appendRow([
      excel_lib.TextCellValue('Generated on: ${DateFormat('MMM dd, yyyy').format(DateTime.now())}'),
    ]);
    sheetObject.appendRow([excel_lib.TextCellValue('')]);

    sheetObject.appendRow([
      excel_lib.TextCellValue('Summary'),
    ]);
    sheetObject.appendRow([
      excel_lib.TextCellValue('Total Revenue:'),
      excel_lib.TextCellValue('\$${totalRevenue.toStringAsFixed(2)}'),
    ]);
    sheetObject.appendRow([
      excel_lib.TextCellValue('Total Cost:'),
      excel_lib.TextCellValue('\$${totalCost.toStringAsFixed(2)}'),
    ]);
    sheetObject.appendRow([
      excel_lib.TextCellValue('Balance:'),
      excel_lib.TextCellValue('\$${balance.toStringAsFixed(2)}'),
    ]);
    sheetObject.appendRow([excel_lib.TextCellValue('')]);

    sheetObject.appendRow([
      excel_lib.TextCellValue('Revenue Entries'),
    ]);
    sheetObject.appendRow([
      excel_lib.TextCellValue('Date'),
      excel_lib.TextCellValue('Description'),
      excel_lib.TextCellValue('Amount'),
    ]);
    for (var entry in revenueEntries) {
      sheetObject.appendRow([
        excel_lib.TextCellValue(DateFormat('MMM dd, yyyy').format(entry.date)),
        excel_lib.TextCellValue(entry.description),
        excel_lib.TextCellValue('\$${entry.amount.toStringAsFixed(2)}'),
      ]);
    }
    sheetObject.appendRow([excel_lib.TextCellValue('')]);

    sheetObject.appendRow([
      excel_lib.TextCellValue('Cost Entries'),
    ]);
    sheetObject.appendRow([
      excel_lib.TextCellValue('Date'),
      excel_lib.TextCellValue('Description'),
      excel_lib.TextCellValue('Amount'),
    ]);
    for (var entry in costEntries) {
      sheetObject.appendRow([
        excel_lib.TextCellValue(DateFormat('MMM dd, yyyy').format(entry.date)),
        excel_lib.TextCellValue(entry.description),
        excel_lib.TextCellValue('\$${entry.amount.toStringAsFixed(2)}'),
      ]);
    }

    try {
      final output = await getApplicationDocumentsDirectory();
      final file = File('${output.path}/finance_report_${DateTime.now().millisecondsSinceEpoch}.xlsx');

      var fileBytes = excelFile.save();
      if (fileBytes != null) {
        await file.writeAsBytes(fileBytes);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Excel exported to: ${file.path}')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error exporting Excel: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Finance Tracker', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSummaryCard(),
              const SizedBox(height: 24),
              _buildInputCard(),
              const SizedBox(height: 24),
              _buildActionButtons(),
              const SizedBox(height: 24),
              _buildExportButtons(),
              const SizedBox(height: 24),
              if (_showRevenue) _buildEntriesList(true),
              if (_showCost) _buildEntriesList(false),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            const Text(
              'Financial Summary',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C3E50),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem(
                  'Revenue',
                  '\$${totalRevenue.toStringAsFixed(2)}',
                  Colors.green,
                  Icons.trending_up,
                ),
                _buildSummaryItem(
                  'Cost',
                  '\$${totalCost.toStringAsFixed(2)}',
                  Colors.red,
                  Icons.trending_down,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: balance >= 0 ? Colors.green.shade50 : Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    balance >= 0 ? Icons.account_balance_wallet : Icons.warning,
                    color: balance >= 0 ? Colors.green : Colors.red,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Balance: \$${balance.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: balance >= 0 ? Colors.green.shade700 : Colors.red.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value, Color color, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.grey,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildInputCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Add New Entry',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2C3E50),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixIcon: const Icon(Icons.attach_money),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _descriptionController,
              decoration: InputDecoration(
                labelText: 'Description',
                prefixIcon: const Icon(Icons.description),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () => _selectDate(context),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today, color: Colors.grey),
                    const SizedBox(width: 12),
                    Text(
                      'Date: ${DateFormat('MMM dd, yyyy').format(_selectedDate)}',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _addEntry(true),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Revenue'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _addEntry(false),
                    icon: const Icon(Icons.remove),
                    label: const Text('Add Cost'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _showRevenue = !_showRevenue;
                _showCost = false;
              });
            },
            icon: const Icon(Icons.list),
            label: Text(_showRevenue ? 'Hide Revenue' : 'Show All Revenue'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF3498DB),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () {
              setState(() {
                _showCost = !_showCost;
                _showRevenue = false;
              });
            },
            icon: const Icon(Icons.list),
            label: Text(_showCost ? 'Hide Cost' : 'Show All Cost'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE74C3C),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExportButtons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _exportToPDF,
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('Export PDF'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _exportToExcel,
            icon: const Icon(Icons.table_chart),
            label: const Text('Export Excel'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEntriesList(bool isRevenue) {
    final entries = isRevenue ? revenueEntries : costEntries;
    final color = isRevenue ? Colors.green : Colors.red;
    final title = isRevenue ? 'Revenue Entries' : 'Cost Entries';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C3E50),
            ),
          ),
        ),
        if (entries.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Center(
                child: Text(
                  'No ${isRevenue ? "revenue" : "cost"} entries yet',
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
            ),
          )
        else
          ...entries.map((entry) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(
                backgroundColor: color.withOpacity(0.1),
                child: Icon(
                  isRevenue ? Icons.arrow_upward : Icons.arrow_downward,
                  color: color,
                ),
              ),
              title: Text(
                entry.description,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
              subtitle: Text(
                DateFormat('MMM dd, yyyy').format(entry.date),
                style: const TextStyle(color: Colors.grey),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '\$${entry.amount.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.grey),
                    onPressed: () => _deleteEntry(entry.id),
                  ),
                ],
              ),
            ),
          )),
      ],
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }
}

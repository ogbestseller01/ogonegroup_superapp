import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../config/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../models/job.dart';
import '../../models/ticket.dart';
import '../../providers/job_provider.dart';
import '../../widgets/status_ticker.dart';

String _formatDateTime(DateTime? d) {
  if (d == null) return '—';
  final l = d.toLocal();
  return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year} '
      '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

/// Tickets are created automatically with each job and complete with it.
class TicketsScreen extends StatefulWidget {
  const TicketsScreen({super.key});

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> {
  // ── Kept constants ─────────────────────────────────────
  static const List<int> _limits = [25, 50, 100, 200];
  static const List<String?> _statuses = <String?>[
    null,          // All
    'pending',
    'on-progress',
    'completed',
  ];

  final _searchCtrl = TextEditingController();

  String _query = '';
  TicketSortKey _sort = TicketSortKey.newest;
  int _limit = 50;
  String? _statusFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<JobProvider>().loadJobs();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  /// Client-side pipeline: status → search → sort → limit.
  List<Job> _visible(List<Job> all) {
    Iterable<Job> list = all.where((j) => j.ticket != null);

    if (_statusFilter != null) {
      list = list.where((j) => j.ticket!.status == _statusFilter);
    }
    if (_query.trim().isNotEmpty) {
      list = list.where((j) => j.ticket!.matchesQuery(_query));
    }

    final sorted = list.toList()
      ..sort((a, b) => a.ticket!.compareBy(_sort, b.ticket!));

    return sorted.length > _limit ? sorted.sublist(0, _limit) : sorted;
  }

  Future<void> _printOrDownloadPdf(Job job, AppLocalizations l10n) async {
    final t = job.ticket!;
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Padding(
            padding: const pw.EdgeInsets.all(24),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('NEARBYFUNDI TICKET',
                        style: pw.TextStyle(
                            fontSize: 18, fontWeight: pw.FontWeight.bold)),
                    pw.Text(t.ticketNumber,
                        style: const pw.TextStyle(
                            fontSize: 14, color: PdfColors.grey700)),
                  ],
                ),
                pw.Divider(height: 30),
                pw.Text(t.title,
                    style: pw.TextStyle(
                        fontSize: 22, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 10),
                pw.Text('Status: ${Job.statusLabelFor(t.status)}',
                    style: pw.TextStyle(
                        fontSize: 14, fontWeight: pw.FontWeight.bold)),
                if (t.description != null && t.description!.isNotEmpty) ...[
                  pw.SizedBox(height: 15),
                  pw.Text('Description:',
                      style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold, fontSize: 14)),
                  pw.SizedBox(height: 5),
                  pw.Text(t.description!,
                      style: const pw.TextStyle(
                          fontSize: 13, color: PdfColors.grey800)),
                ],
                pw.SizedBox(height: 20),
                pw.Divider(),
                pw.SizedBox(height: 10),
                pw.Text(
                    '${l10n.fundiNameLabel}: ${t.technicianName ?? job.technicianName}'),
                pw.SizedBox(height: 5),
                pw.Text('${l10n.jobNumberLabel}: ${job.jobNumber}'),
                if (t.isCompleted) ...[
                  pw.SizedBox(height: 5),
                  pw.Text(
                      '${l10n.completedOn}: ${_formatDateTime(t.completedAt)}'),
                ],
              ],
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Ticket_${t.ticketNumber.isNotEmpty ? t.ticketNumber : job.jobNumber}.pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<JobProvider>();
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final hPad = MediaQuery.of(context).size.width > 600 ? 28.0 : 16.0;

    final all = provider.jobsWithTicket;
    final items = _visible(all);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          l10n.tickets,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20),
        ),
        elevation: 0,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          // ── Sort ────────────────────────────────────
          PopupMenuButton<TicketSortKey>(
            icon: const Icon(Icons.sort_rounded, color: Colors.white),
            tooltip: 'Sort',
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (_) => TicketSortKey.values
                .map((k) => PopupMenuItem(
              value: k,
              child: Row(
                children: [
                  Icon(
                    k == _sort
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color:
                    k == _sort ? AppTheme.primary : theme.hintColor,
                  ),
                  const SizedBox(width: 10),
                  Text(k.label),
                ],
              ),
            ))
                .toList(),
          ),
          // ── Limit ───────────────────────────────────
          PopupMenuButton<int>(
            icon: const Icon(Icons.tune_rounded, color: Colors.white),
            tooltip: 'Limit',
            onSelected: (v) => setState(() => _limit = v),
            itemBuilder: (_) => _limits
                .map((n) => PopupMenuItem(
              value: n,
              child: Row(
                children: [
                  Icon(
                    n == _limit
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color:
                    n == _limit ? AppTheme.primary : theme.hintColor,
                  ),
                  const SizedBox(width: 10),
                  Text('Show $n'),
                ],
              ),
            ))
                .toList(),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: provider.loadJobs,
            tooltip: l10n.refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Search field ────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 0),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search tickets…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                ),
                filled: true,
                fillColor: theme.colorScheme.surface,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // ── Status chips ────────────────────────────
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 0),
              children: _statuses.map((s) {
                final selected = _statusFilter == s;
                final label =
                s == null ? 'All' : Job.statusLabelFor(s);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: selected,
                    onSelected: (_) => setState(() => _statusFilter = s),
                    selectedColor: AppTheme.primary.withOpacity(0.15),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight:
                      selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? AppTheme.primary
                          : theme.colorScheme.onSurface.withOpacity(0.7),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          // ── List ────────────────────────────────────
          Expanded(
            child: RefreshIndicator(
              onRefresh: provider.loadJobs,
              color: AppTheme.primary,
              child: provider.isLoading && provider.jobs.isEmpty
                  ? const Center(
                  child:
                  CircularProgressIndicator(color: AppTheme.primary))
                  : items.isEmpty
                  ? _emptyState(l10n, theme)
                  : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 28),
                itemCount: items.length + 1,
                itemBuilder: (_, i) {
                  if (i == items.length) {
                    return Padding(
                      padding:
                      const EdgeInsets.only(top: 8, bottom: 4),
                      child: Center(
                        child: Text(
                          'Showing ${items.length} of ${all.length} tickets',
                          style:
                          theme.textTheme.bodySmall?.copyWith(
                            color: theme.hintColor,
                          ),
                        ),
                      ),
                    );
                  }
                  return _ticketCard(items[i], l10n, theme);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(AppLocalizations l10n, ThemeData theme) {
    final searching = _query.isNotEmpty || _statusFilter != null;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 100),
        Icon(
          searching
              ? Icons.search_off_rounded
              : Icons.confirmation_number_outlined,
          size: 72,
          color: theme.hintColor.withOpacity(0.35),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            searching ? 'No matching tickets' : l10n.noTicketsYet,
            style: theme.textTheme.titleMedium?.copyWith(
                color: theme.hintColor, fontWeight: FontWeight.w600),
          ),
        ),
        if (!searching) ...[
          const SizedBox(height: 6),
          Center(
            child: Text(
              l10n.noTicketsHint,
              textAlign: TextAlign.center,
              style:
              theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor),
            ),
          ),
        ],
      ],
    );
  }

  Widget _ticketCard(Job job, AppLocalizations l10n, ThemeData theme) {
    final t = job.ticket!;
    final color = Job.statusColorFor(t.status);
    final fundi = t.technicianName ?? job.technicianName;
    final sub = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── HEADER ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.confirmation_number_outlined,
                    color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Ticket Title (Service)
                    Text(
                      t.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    // Subtext: TKT Number & Job Number
                    Text(
                      'TKT: ${t.ticketNumber}  •  JOB: ${job.jobNumber}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: sub,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusTicker(
                    label: Job.statusLabelFor(t.status),
                    color: color,
                    live: !t.isCompleted,
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 28,
                    child: TextButton.icon(
                      onPressed: () => _printOrDownloadPdf(job, l10n),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: Icon(Icons.print_rounded,
                          size: 14, color: theme.colorScheme.primary),
                      label: Text(
                        'PDF',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // ── DESCRIPTION with Label ──
          if (t.description != null && t.description!.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              '${l10n.descriptionLabel}:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: sub,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              t.description!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
              ),
            ),
          ],

          const SizedBox(height: 16),
          Divider(color: sub.withOpacity(0.2), height: 1),
          const SizedBox(height: 12),

          // ── FOOTER (Fundi & Date) ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.handyman_rounded, size: 14, color: sub),
                    const SizedBox(width: 6),
                    Expanded(
                      child: RichText(
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        text: TextSpan(
                          style: TextStyle(
                            fontSize: 12.5,
                            fontFamily: 'Roboto', // Ensure this matches your app font
                            color: sub,
                          ),
                          children: [
                            TextSpan(
                              text: '${l10n.fundiNameLabel}: ',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            TextSpan(
                              text: fundi,
                              style: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.8)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (t.isCompleted) ...[
                const SizedBox(width: 10),
                Row(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded,
                        size: 14, color: AppTheme.success),
                    const SizedBox(width: 4),
                    Text(
                      _formatDateTime(t.completedAt),
                      style: TextStyle(fontSize: 12, color: sub),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
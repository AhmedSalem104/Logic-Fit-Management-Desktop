import 'package:top_gym_app/l10n/logic_fit_localizations.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../data/local/app_database.dart';
import '../../domain/app_brand.dart';
import '../../features/settings/domain/system_settings.dart';
import '../../features/reports/domain/gym_report.dart';
import '../../features/programs/domain/program_print_models.dart';
import '../../design_system/formatters/top_gym_display_format.dart';

/// One local print pipeline for member QR cards, subscriptions, and receipts.
/// PDF branding is read from device-local settings for each document.
class LogicFitPrintService {
  static String _printSafe(String value) =>
      value.replaceAll(RegExp(r'[\u2066-\u2069]'), '');

  const LogicFitPrintService();

  Future<Uint8List> buildProgramPdf({
    required SystemSettings settings,
    required String title,
    required String subject,
    required String branchName,
    required String coachName,
    required int version,
    required List<(String, String)> details,
    required List<ProgramPrintSection> sections,
    required bool landscape,
  }) async {
    final theme = await _theme(settings);
    final rtl = !theme.strings.isEnglish;
    final document = pw.Document(title: title, author: AppBrand.name);
    final documentDetails = details
        .where((item) => item.$1 != theme.strings.message('programPerson'))
        .toList(growable: false);
    document.addPage(
      pw.MultiPage(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 30, 28, 34),
        theme: theme.textTheme,
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        maxPages: 400,
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _programDocumentHeader(theme, settings, title),
            pw.SizedBox(height: 5),
            pw.Text(
              '${theme.strings.message('programPdfSubject')}: $subject  •  ${theme.strings.message('programPdfCoach')}: $coachName  •  ${theme.strings.message('auditBranch')}: $branchName  •  v$version',
              textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
              style: pw.TextStyle(fontSize: 7.5, color: theme.muted),
            ),
            pw.SizedBox(height: 5),
          ],
        ),
        footer: (context) => pw.Column(
          children: [
            _footer(theme, settings),
            pw.SizedBox(height: 4),
            pw.Text(
              '${context.pageNumber} / ${context.pagesCount}',
              style: pw.TextStyle(fontSize: 8, color: theme.muted),
            ),
          ],
        ),
        build: (_) => [
          if (documentDetails.isNotEmpty) ...[
            _programMetaStrip(theme, documentDetails, rtl),
            pw.SizedBox(height: 7),
          ],
          for (final section in sections)
            ..._programSectionWidgets(theme, section, rtl, landscape),
        ],
      ),
    );
    return document.save();
  }

  /// Immutable filtered data supplied by the authorized report query. Uses the
  /// same fonts, logo, branding, bidi handling and native print/save pipeline.
  Future<Uint8List> buildTablePdf({
    required SystemSettings settings,
    required String title,
    required String scope,
    required List<String> columns,
    required List<List<String>> rows,
    List<String> summary = const [],
  }) async {
    final theme = await _theme(settings),
        document = pw.Document(title: title, author: 'Logic Fit');
    final rtl = !theme.strings.isEnglish;
    document.addPage(
      pw.MultiPage(
        pageFormat: columns.length > 6
            ? PdfPageFormat.a4.landscape
            : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(26),
        theme: theme.textTheme,
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        maxPages: 2000,
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            _header(theme, settings, title),
            pw.SizedBox(height: 8),
            pw.Text(
              _printSafe(scope),
              style: pw.TextStyle(fontSize: 9, color: theme.muted),
            ),
            pw.SizedBox(height: 12),
          ],
        ),
        footer: (context) => pw.Column(
          children: [
            _footer(theme, settings),
            pw.Text(
              '${context.pageNumber} / ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8),
            ),
          ],
        ),
        build: (_) => [
          if (summary.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 12),
              child: pw.Wrap(
                spacing: 14,
                runSpacing: 8,
                children: [
                  for (final text in summary)
                    pw.Text(
                      _printSafe(text),
                      style: pw.TextStyle(fontSize: 10, color: theme.ink),
                    ),
                ],
              ),
            ),
          pw.TableHelper.fromTextArray(
            headers: rtl ? columns.reversed.toList() : columns,
            data: rows
                .map(
                  (row) => (rtl ? row.reversed : row).map(_printSafe).toList(),
                )
                .toList(),
            border: pw.TableBorder.all(color: theme.border, width: .4),
            headerDecoration: pw.BoxDecoration(color: theme.primary),
            headerStyle: pw.TextStyle(
              color: _onColor(theme.primary),
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
            headerDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
            cellBuilder: (_, value, _) => pw.Text(
              _printSafe('$value'),
              textDirection: _dataDirection(_printSafe('$value')),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 8, color: theme.ink),
            ),
            cellAlignment: pw.Alignment.center,
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 5,
              vertical: 7,
            ),
            oddRowDecoration: pw.BoxDecoration(color: theme.canvas),
          ),
        ],
      ),
    );
    return document.save();
  }

  static const _qrPayloadPrefix = 'TOPGYM:';

  Future<Uint8List> buildReportPdf({
    required GymReport report,
    required SystemSettings settings,
  }) async {
    final theme = await _theme(settings);
    final document = pw.Document(
      title: report.filter.kind.localizedTitle(theme.strings),
      author: 'Logic Fit',
    );
    final columns = report.filter.kind.localizedColumns(theme.strings);
    final landscape = columns.length > 6;
    document.addPage(
      pw.MultiPage(
        pageFormat: landscape ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(26),
        theme: theme.textTheme,
        textDirection: theme.strings.isEnglish
            ? pw.TextDirection.ltr
            : pw.TextDirection.rtl,
        maxPages: 2000,
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: theme.primary,
                borderRadius: pw.BorderRadius.circular(12),
              ),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 5),
                      child: pw.Text(
                        '${settings.clubName}  |  ${report.filter.kind.localizedTitle(theme.strings)}',
                        style: pw.TextStyle(
                          fontSize: 16,
                          color: _onColor(theme.primary),
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  pw.Container(
                    width: 36,
                    height: 36,
                    padding: const pw.EdgeInsets.all(4),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.white,
                      borderRadius: pw.BorderRadius.circular(8),
                    ),
                    child: pw.Image(theme.logo),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Wrap(
              spacing: 6,
              children: [
                pw.Text(
                  report.branchName,
                  textDirection: _dataDirection(report.branchName),
                  style: pw.TextStyle(fontSize: 9, color: theme.muted),
                ),
                pw.Text(
                  report.localizedScopeLabel(theme.strings),
                  style: pw.TextStyle(fontSize: 9, color: theme.muted),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
          ],
        ),
        footer: (context) => pw.Column(
          children: [
            pw.Divider(color: theme.border),
            pw.Text(
              '${context.pageNumber} / ${context.pagesCount} · Logic Fit',
              style: pw.TextStyle(fontSize: 8, color: theme.muted),
            ),
            _footer(theme, settings),
          ],
        ),
        build: (_) => [
          pw.Text(
            theme.strings.message('results9d4e16', [
              report.count,
              report.totalMinor == null
                  ? ''
                  : theme.strings.message('total8ad761', [
                      GymReport.money(
                        report.totalMinor!,
                        locale: settings.locale,
                        isolate: false,
                      ),
                    ]),
            ]),
            style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          if (report.metrics.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 10),
              child: pw.Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final metric in report.metrics.entries)
                    pw.Container(
                      width: landscape ? 149 : 240,
                      padding: const pw.EdgeInsets.all(8),
                      decoration: pw.BoxDecoration(
                        color: theme.canvas,
                        border: pw.Border.all(color: theme.border),
                        borderRadius: pw.BorderRadius.circular(8),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            theme.strings.message(metric.key),
                            style: pw.TextStyle(
                              fontSize: 8,
                              color: theme.muted,
                            ),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            [
                                  'sessionCount',
                                  'sessionVisits',
                                ].contains(metric.key)
                                ? TopGymDisplayFormat.number(
                                    metric.value,
                                    isolate: false,
                                  )
                                : GymReport.money(
                                    metric.value,
                                    locale: settings.locale,
                                    isolate: false,
                                  ),
                            style: pw.TextStyle(
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          for (final group in report.breakdowns.entries)
            pw.Wrap(
              spacing: 6,
              children: [
                pw.Text(
                  '${theme.strings.message(group.key)}:',
                  style: const pw.TextStyle(fontSize: 9),
                ),
                for (final entry in group.value.entries)
                  pw.Text(
                    '${entry.key} (${entry.value})',
                    textDirection: _dataDirection(entry.key),
                    style: const pw.TextStyle(fontSize: 9),
                  ),
              ],
            ),
          for (final filter in report.appliedFilters.entries)
            pw.Text(
              '${theme.strings.message(filter.key)}: ${filter.value}',
              style: const pw.TextStyle(fontSize: 9),
            ),
          if (report.filter.search.isNotEmpty)
            pw.Text(
              theme.strings.message('searchce7961', [report.filter.search]),
              style: const pw.TextStyle(fontSize: 9),
            ),
          if (report.filter.status.isNotEmpty)
            pw.Text(
              theme.strings.message('filter835e19', [
                report.filter.kind.localizedStatuses(
                  theme.strings,
                )[report.filter.status],
              ]),
              style: const pw.TextStyle(fontSize: 9),
            ),
          pw.SizedBox(height: 10),
          if (report.rows.isEmpty)
            pw.Text(theme.strings.message('noRecordsMatchTheseFilters205cf4'))
          else
            pw.TableHelper.fromTextArray(
              columnWidths: report.filter.kind == GymReportKind.sessions
                  ? {
                      for (var i = 0; i < columns.length; i++)
                        i: pw.FlexColumnWidth(
                          (theme.strings.isEnglish
                              ? [
                                  1.6,
                                  1.3,
                                  1.1,
                                  1.2,
                                  1.1,
                                  1.1,
                                  1.1,
                                  .9,
                                  1.3,
                                  1.1,
                                  .9,
                                  .9,
                                ]
                              : [
                                  .9,
                                  .9,
                                  1.1,
                                  1.3,
                                  .9,
                                  1.1,
                                  1.1,
                                  1.1,
                                  1.2,
                                  1.1,
                                  1.3,
                                  1.6,
                                ])[i],
                        ),
                    }
                  : const {},
              headers: theme.strings.isEnglish
                  ? columns
                  : columns.reversed.toList(),
              data: report.rows.map((r) {
                final cells = report.localizedCells(
                  r,
                  theme.strings,
                  isolateMoney: false,
                );
                return theme.strings.isEnglish
                    ? cells
                    : cells.reversed.toList();
              }).toList(),
              border: pw.TableBorder.all(color: theme.border, width: .4),
              headerDecoration: pw.BoxDecoration(color: theme.primary),
              headerStyle: pw.TextStyle(
                color: _onColor(theme.primary),
                fontSize: report.filter.kind == GymReportKind.sessions ? 8 : 9,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: pw.TextStyle(fontSize: 8, color: theme.ink),
              headerDirection: theme.strings.isEnglish
                  ? pw.TextDirection.ltr
                  : pw.TextDirection.rtl,
              cellBuilder: (_, value, _) => pw.Text(
                '$value',
                textDirection: _dataDirection('$value'),
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 8, color: theme.ink),
              ),
              cellAlignment: pw.Alignment.center,
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 7,
              ),
              oddRowDecoration: pw.BoxDecoration(color: theme.canvas),
            ),
        ],
      ),
    );
    return document.save();
  }

  String memberQrPayload(Member member) =>
      '$_qrPayloadPrefix${member.qrToken ?? member.memberCode}';

  Future<Uint8List> buildMemberQrPdf({
    required Member member,
    required SystemSettings settings,
    PdfPageFormat pageFormat = PdfPageFormat.a6,
  }) async {
    final theme = await _theme(settings);
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(22),
        theme: theme.textTheme,
        build: (_) => pw.Directionality(
          textDirection: theme.strings.isEnglish
              ? pw.TextDirection.ltr
              : pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _header(
                theme,
                settings,
                theme.strings.message('memberQrCard201865'),
              ),
              pw.SizedBox(height: 14),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(14),
                  decoration: _cardDecoration(theme),
                  child: pw.Column(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
                    children: [
                      pw.Text(
                        member.name,
                        textDirection: _dataDirection(member.name),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                          color: theme.ink,
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Center(
                          child: pw.FittedBox(
                            child: pw.Container(
                              padding: const pw.EdgeInsets.all(8),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.white,
                                borderRadius: pw.BorderRadius.circular(12),
                              ),
                              child: pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(),
                                data: memberQrPayload(member),
                                width: 110,
                                height: 110,
                              ),
                            ),
                          ),
                        ),
                      ),
                      _keyValue(
                        theme,
                        theme.strings.message('memberCode94741d'),
                        member.memberCode,
                      ),
                      _keyValue(
                        theme,
                        theme.strings.message('phone760c65'),
                        member.phone,
                      ),
                      pw.Text(
                        theme.strings.message(
                          'thisCodeIdentifiesTheMemberOnly3a8613',
                        ),
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 8, color: theme.muted),
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(height: 10),
              _footer(theme, settings),
            ],
          ),
        ),
      ),
    );
    return document.save();
  }

  Future<Uint8List> buildSubscriptionPdf({
    required Member member,
    required Subscription? subscription,
    required SystemSettings settings,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
  }) async {
    final theme = await _theme(settings);
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(30),
        theme: theme.textTheme,
        build: (_) => pw.Directionality(
          textDirection: theme.strings.isEnglish
              ? pw.TextDirection.ltr
              : pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _header(
                theme,
                settings,
                theme.strings.message('membershipDetails7be2bb'),
              ),
              pw.SizedBox(height: 16),
              _section(theme, theme.strings.message('memberDetails8df84a'), [
                _keyValue(
                  theme,
                  theme.strings.message('memberNamecd9e58'),
                  member.name,
                ),
                _keyValue(
                  theme,
                  theme.strings.message('memberCode94741d'),
                  member.memberCode,
                ),
                _keyValue(
                  theme,
                  theme.strings.message('phoneNumber211cce'),
                  member.phone,
                ),
              ]),
              pw.SizedBox(height: 12),
              if (subscription case final sub?)
                _section(
                  theme,
                  theme.strings.message('membershipDetailsb5c2a0'),
                  [
                    _keyValue(
                      theme,
                      theme.strings.message('packagebcbc89'),
                      sub.planNameSnapshot,
                    ),
                    _keyValue(
                      theme,
                      theme.strings.message('membershipTypeba6625'),
                      sub.membershipTypeNameSnapshot,
                    ),
                    _keyValue(
                      theme,
                      theme.strings.message('membershipStart0bd829'),
                      _date(sub.startDate, settings.dateFormat),
                    ),
                    _keyValue(
                      theme,
                      theme.strings.message('membershipEnd72c160'),
                      _date(sub.endDateInclusive, settings.dateFormat),
                    ),
                    _keyValue(
                      theme,
                      theme.strings.message('originalPrice351ce2'),
                      _money(theme, sub.originalPriceMinor),
                    ),
                    _keyValue(
                      theme,
                      theme.strings.message('discount57092d'),
                      _discount(theme, sub),
                    ),
                    _keyValue(
                      theme,
                      theme.strings.message('totalAmountDue1eae39'),
                      _money(theme, sub.finalPriceMinor),
                      emphasize: true,
                    ),
                    _keyValue(
                      theme,
                      theme.strings.message('statusd63704'),
                      _subscriptionStatus(theme, sub.status),
                    ),
                  ],
                )
              else
                _section(
                  theme,
                  theme.strings.message('membershipDetailsb5c2a0'),
                  [
                    pw.Text(
                      theme.strings.message(
                        'noSavedMembershipForThisMemberb89c22',
                      ),
                      style: pw.TextStyle(color: theme.muted),
                    ),
                  ],
                ),
              pw.SizedBox(height: 14),
              pw.Center(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(8),
                  decoration: _cardDecoration(theme),
                  child: pw.BarcodeWidget(
                    barcode: pw.Barcode.qrCode(),
                    data: memberQrPayload(member),
                    width: 92,
                    height: 92,
                  ),
                ),
              ),
              pw.Spacer(),
              _footer(theme, settings),
            ],
          ),
        ),
      ),
    );
    return document.save();
  }

  Future<Uint8List> buildPaymentReceiptPdf({
    required Member member,
    required Subscription subscription,
    required Payment payment,
    required SystemSettings settings,
    PdfPageFormat pageFormat = PdfPageFormat.a5,
  }) async {
    final theme = await _theme(settings);
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.all(28),
        theme: theme.textTheme,
        build: (_) => pw.Directionality(
          textDirection: theme.strings.isEnglish
              ? pw.TextDirection.ltr
              : pw.TextDirection.rtl,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _header(
                theme,
                settings,
                theme.strings.message('collectionReceiptb14e11'),
              ),
              pw.SizedBox(height: 14),
              _section(theme, theme.strings.message('receiptDetails1f1588'), [
                _keyValue(
                  theme,
                  theme.strings.message('transactionId6ee25c'),
                  _receiptNumber(payment.id),
                ),
                _keyValue(
                  theme,
                  theme.strings.message('collectionDatefbb60d'),
                  _date(payment.paidAt, settings.dateFormat),
                ),
                _keyValue(
                  theme,
                  theme.strings.message('paymentMethodc37662'),
                  _paymentMethod(theme, payment.method),
                ),
                _keyValue(
                  theme,
                  theme.strings.message('memberNamecd9e58'),
                  member.name,
                ),
                _keyValue(
                  theme,
                  theme.strings.message('memberCode94741d'),
                  member.memberCode,
                ),
                _keyValue(
                  theme,
                  theme.strings.message('packagebcbc89'),
                  subscription.planNameSnapshot,
                ),
                _keyValue(
                  theme,
                  theme.strings.message('membershipTypeba6625'),
                  subscription.membershipTypeNameSnapshot,
                ),
                _keyValue(
                  theme,
                  theme.strings.message('amountCollected24b270'),
                  _money(theme, payment.amountMinor),
                  emphasize: true,
                ),
                if (payment.voidedAt != null)
                  _keyValue(
                    theme,
                    theme.strings.message('statusd63704'),
                    theme.strings.message('cancelled91b1e1'),
                  ),
              ]),
              pw.Spacer(),
              _footer(theme, settings),
            ],
          ),
        ),
      ),
    );
    return document.save();
  }

  Future<bool> printPdf(Uint8List bytes) =>
      Printing.layoutPdf(onLayout: (_) async => bytes);

  /// Opens a save dialog and writes the PDF to the user-selected path.
  /// Returns null when the user cancels the dialog.
  Future<String?> savePdf({
    required Uint8List bytes,
    required String suggestedName,
  }) async {
    final saveLocation = await getSaveLocation(
      suggestedName: suggestedName.toLowerCase().endsWith('.pdf')
          ? suggestedName
          : '$suggestedName.pdf',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'PDF', extensions: ['pdf']),
      ],
    );
    if (saveLocation == null) return null;
    var path = saveLocation.path;
    if (!path.toLowerCase().endsWith('.pdf')) path = '$path.pdf';
    await File(path).writeAsBytes(bytes, flush: true);
    return path;
  }

  Future<_PrintTheme> _theme(SystemSettings settings) async {
    final data = await rootBundle.load('assets/fonts/Cairo-Variable.ttf');
    final font = pw.Font.ttf(data);
    final logoData = await rootBundle.load(
      'assets/branding/logic_fit_app_icon.png',
    );
    return _PrintTheme(
      strings: L10n(settings.locale),
      primary: PdfColor.fromInt(settings.primaryColor),
      secondary: PdfColor.fromInt(settings.secondaryColor),
      ink: const PdfColor.fromInt(0xff242733),
      muted: const PdfColor.fromInt(0xff697180),
      border: const PdfColor.fromInt(0xffe3e5ed),
      canvas: const PdfColor.fromInt(0xfff7f8fc),
      textTheme: pw.ThemeData.withFont(
        base: font,
        bold: font,
        italic: font,
        boldItalic: font,
      ),
      logo: pw.MemoryImage(
        logoData.buffer.asUint8List(
          logoData.offsetInBytes,
          logoData.lengthInBytes,
        ),
      ),
    );
  }

  pw.Widget _header(_PrintTheme theme, SystemSettings settings, String title) {
    final club = settings.clubName.trim().isEmpty
        ? AppBrand.name
        : settings.clubName.trim();
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: pw.BoxDecoration(
        color: theme.primary,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(
            width: 5,
            height: 42,
            decoration: pw.BoxDecoration(
              color: theme.secondary,
              borderRadius: pw.BorderRadius.circular(3),
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  club,
                  textDirection: _dataDirection(club),
                  style: pw.TextStyle(
                    color: _onColor(theme.primary),
                    fontSize: 17,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    color: _onColor(theme.primary),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          pw.Container(
            width: 42,
            height: 42,
            padding: const pw.EdgeInsets.all(4),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(9),
            ),
            child: pw.Image(theme.logo, fit: pw.BoxFit.contain),
          ),
        ],
      ),
    );
  }

  pw.Widget _programDocumentHeader(
    _PrintTheme theme,
    SystemSettings settings,
    String title,
  ) {
    final club = settings.clubName.trim().isEmpty
        ? AppBrand.name
        : settings.clubName.trim();
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: pw.BoxDecoration(
        color: theme.primary,
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Row(
        children: [
          pw.Container(
            width: 4,
            height: 30,
            decoration: pw.BoxDecoration(
              color: theme.secondary,
              borderRadius: pw.BorderRadius.circular(2),
            ),
          ),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  club,
                  textDirection: _dataDirection(club),
                  style: pw.TextStyle(
                    color: _onColor(theme.primary),
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.Text(
                  title,
                  textDirection: _dataDirection(title),
                  style: pw.TextStyle(
                    color: _onColor(theme.primary),
                    fontSize: 8,
                  ),
                ),
              ],
            ),
          ),
          pw.Container(
            width: 30,
            height: 30,
            padding: const pw.EdgeInsets.all(3),
            decoration: pw.BoxDecoration(
              color: PdfColors.white,
              borderRadius: pw.BorderRadius.circular(7),
            ),
            child: pw.Image(theme.logo, fit: pw.BoxFit.contain),
          ),
        ],
      ),
    );
  }

  pw.Widget _programMetaStrip(
    _PrintTheme theme,
    List<(String, String)> details,
    bool rtl,
  ) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    decoration: pw.BoxDecoration(
      color: theme.canvas,
      border: pw.Border.all(color: theme.border, width: .5),
      borderRadius: pw.BorderRadius.circular(8),
    ),
    child: pw.Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (final detail in details)
          pw.RichText(
            textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
            text: pw.TextSpan(
              style: pw.TextStyle(fontSize: 7.5, color: theme.ink),
              children: [
                pw.TextSpan(
                  text: '${detail.$1}: ',
                  style: pw.TextStyle(
                    fontSize: 7.5,
                    color: theme.muted,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.TextSpan(text: detail.$2),
              ],
            ),
          ),
      ],
    ),
  );

  pw.Widget _section(_PrintTheme theme, String title, List<pw.Widget> rows) =>
      pw.Container(
        padding: const pw.EdgeInsets.all(14),
        decoration: _cardDecoration(theme),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              children: [
                pw.Container(
                  width: 4,
                  height: 14,
                  decoration: pw.BoxDecoration(
                    color: theme.secondary,
                    borderRadius: pw.BorderRadius.circular(2),
                  ),
                ),
                pw.SizedBox(width: 7),
                pw.Text(
                  title,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: theme.ink,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            ...rows,
          ],
        ),
      );

  List<pw.Widget> _programSectionWidgets(
    _PrintTheme theme,
    ProgramPrintSection section,
    bool rtl,
    bool landscape,
  ) {
    final heading = _programSectionHeading(theme, section, rtl);
    final workoutColumnWidths = <pw.TableColumnWidth>[
      const pw.FlexColumnWidth(1.35),
      const pw.FlexColumnWidth(2),
      const pw.FlexColumnWidth(1),
      const pw.FlexColumnWidth(.85),
      const pw.FlexColumnWidth(1.15),
      const pw.FlexColumnWidth(2),
    ];
    if (section.headers.isNotEmpty && section.foodRows.isNotEmpty) {
      return [
        heading,
        for (final detail in section.details)
          _keyValue(theme, detail.$1, detail.$2),
        pw.SizedBox(height: 5),
        _nutritionFoodTable(
          theme,
          section.headers,
          section.foodRows,
          rtl,
          foodNameColumn: section.foodNameColumn,
        ),
        ..._programImageRows(theme, section.images, landscape),
        pw.SizedBox(height: 10),
      ];
    }
    return [
      heading,
      for (final detail in section.details)
        _keyValue(theme, detail.$1, detail.$2),
      if (section.headers.isNotEmpty && section.rows.isNotEmpty) ...[
        pw.SizedBox(height: 5),
        pw.TableHelper.fromTextArray(
          headers: rtl ? section.headers.reversed.toList() : section.headers,
          data: section.rows
              .map((row) => rtl ? row.reversed.toList() : row)
              .toList(),
          columnWidths: section.headers.length == 6
              ? {
                  for (var index = 0; index < 6; index++)
                    index: workoutColumnWidths[rtl ? 5 - index : index],
                }
              : null,
          border: pw.TableBorder.all(color: theme.border, width: .45),
          headerDecoration: pw.BoxDecoration(color: theme.primary),
          headerStyle: pw.TextStyle(
            color: _onColor(theme.primary),
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
          ),
          headerDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
          cellAlignment: pw.Alignment.center,
          cellPadding: const pw.EdgeInsets.symmetric(
            horizontal: 4,
            vertical: 5,
          ),
          cellStyle: pw.TextStyle(fontSize: 7.5, color: theme.ink),
          cellBuilder: (_, value, _) => pw.Text(
            '$value',
            textDirection: _dataDirection('$value'),
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(fontSize: 7.5, color: theme.ink),
          ),
        ),
      ],
      ..._programImageRows(theme, section.images, landscape),
      pw.SizedBox(height: 10),
    ];
  }

  pw.Widget _programSectionHeading(
    _PrintTheme theme,
    ProgramPrintSection section,
    bool rtl,
  ) => pw.Container(
    padding: const pw.EdgeInsetsDirectional.fromSTEB(9, 5, 9, 5),
    decoration: pw.BoxDecoration(
      color: theme.canvas,
      border: pw.Border(
        left: rtl
            ? pw.BorderSide.none
            : pw.BorderSide(color: theme.secondary, width: 3),
        right: rtl
            ? pw.BorderSide(color: theme.secondary, width: 3)
            : pw.BorderSide.none,
        bottom: pw.BorderSide(color: theme.border, width: .5),
      ),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Expanded(
          child: pw.Text(
            section.title,
            textDirection: _dataDirection(section.title),
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: theme.ink,
            ),
          ),
        ),
        if (section.description?.isNotEmpty == true) ...[
          pw.SizedBox(width: 8),
          pw.Text(
            section.description!,
            textDirection: _dataDirection(section.description!),
            style: pw.TextStyle(fontSize: 8, color: theme.muted),
          ),
        ],
      ],
    ),
  );

  pw.Widget _nutritionFoodTable(
    _PrintTheme theme,
    List<String> headers,
    List<ProgramPrintFoodRow> rows,
    bool rtl, {
    int foodNameColumn = 0,
  }) {
    final foodColumn = foodNameColumn.clamp(0, headers.length - 1);
    final order = [
      for (var i = 0; i < headers.length; i++) rtl ? headers.length - i - 1 : i,
    ];
    return pw.Table(
      border: pw.TableBorder.all(color: theme.border, width: .45),
      columnWidths: {
        for (var i = 0; i < order.length; i++)
          i: pw.FlexColumnWidth(order[i] == foodColumn ? 2.25 : 1),
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: theme.primary),
          children: [
            for (final index in order)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 5,
                ),
                child: pw.Text(
                  headers[index],
                  textDirection: _dataDirection(headers[index]),
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    color: _onColor(theme.primary),
                    fontSize: 7.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        for (var rowIndex = 0; rowIndex < rows.length; rowIndex++)
          pw.TableRow(
            decoration: rowIndex.isOdd
                ? pw.BoxDecoration(color: theme.canvas)
                : null,
            children: [
              for (final index in order)
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: index == foodColumn
                      ? _nutritionFoodNameCell(
                          theme,
                          rows[rowIndex],
                          rtl,
                          labelColumn: foodColumn,
                        )
                      : pw.Text(
                          index < rows[rowIndex].cells.length
                              ? rows[rowIndex].cells[index]
                              : '',
                          textDirection: _dataDirection(
                            index < rows[rowIndex].cells.length
                                ? rows[rowIndex].cells[index]
                                : '',
                          ),
                          textAlign: pw.TextAlign.center,
                          style: pw.TextStyle(fontSize: 7.2, color: theme.ink),
                        ),
                ),
            ],
          ),
      ],
    );
  }

  pw.Widget _nutritionFoodNameCell(
    _PrintTheme theme,
    ProgramPrintFoodRow row,
    bool rtl, {
    int labelColumn = 0,
  }) {
    final label = row.cells.length <= labelColumn ? '' : row.cells[labelColumn];
    final image = row.imageBytes == null
        ? null
        : pw.SizedBox(
            width: 26,
            height: 26,
            child: pw.Image(
              pw.MemoryImage(row.imageBytes!),
              fit: pw.BoxFit.cover,
            ),
          );
    final text = pw.Expanded(
      child: pw.Text(
        label,
        maxLines: 2,
        textDirection: _dataDirection(label),
        style: pw.TextStyle(fontSize: 7.2, color: theme.ink),
      ),
    );
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: rtl
          ? [
              text,
              if (image case final imageValue?) ...[
                pw.SizedBox(width: 4),
                imageValue,
              ],
            ]
          : [
              if (image case final imageValue?) ...[
                imageValue,
                pw.SizedBox(width: 4),
              ],
              text,
            ],
    );
  }

  List<pw.Widget> _programImageRows(
    _PrintTheme theme,
    List<ProgramPrintImagePair> source,
    bool landscape,
  ) {
    final images = source
        .where((image) => image.startBytes != null || image.endBytes != null)
        .toList();
    final perRow = landscape ? 2 : 1;
    return [
      for (var index = 0; index < images.length; index += perRow)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 8),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final image in images.skip(index).take(perRow))
                pw.Expanded(
                  child: pw.Padding(
                    padding: const pw.EdgeInsetsDirectional.only(end: 8),
                    child: _programImageCard(theme, image),
                  ),
                ),
            ],
          ),
        ),
    ];
  }

  pw.Widget _programImageCard(_PrintTheme theme, ProgramPrintImagePair image) =>
      pw.Container(
        padding: const pw.EdgeInsets.all(7),
        decoration: pw.BoxDecoration(
          color: theme.canvas,
          border: pw.Border.all(color: theme.border, width: .5),
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              image.label,
              textDirection: _dataDirection(image.label),
              style: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                color: theme.ink,
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Row(
              children: [
                _programImagePosition(
                  theme,
                  image.startBytes,
                  theme.strings.message('programPdfStartPosition'),
                ),
                _programImagePosition(
                  theme,
                  image.endBytes,
                  theme.strings.message('programPdfEndPosition'),
                ),
              ],
            ),
          ],
        ),
      );

  pw.Widget _programImagePosition(
    _PrintTheme theme,
    Uint8List? bytes,
    String label,
  ) => pw.Expanded(
    child: pw.Column(
      children: [
        pw.Text(label, style: pw.TextStyle(fontSize: 7, color: theme.muted)),
        pw.SizedBox(
          height: 86,
          child: bytes == null
              ? pw.Center(
                  child: pw.Text('—', style: pw.TextStyle(color: theme.muted)),
                )
              : pw.Image(pw.MemoryImage(bytes), fit: pw.BoxFit.contain),
        ),
      ],
    ),
  );

  pw.Widget _keyValue(
    _PrintTheme theme,
    String label,
    String value, {
    bool emphasize = false,
  }) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(vertical: 5),
    decoration: pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: theme.border, width: .45)),
    ),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 90,
          child: pw.Text(
            label,
            textAlign: theme.strings.isEnglish
                ? pw.TextAlign.left
                : pw.TextAlign.right,
            style: pw.TextStyle(
              color: theme.muted,
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Text(
            value,
            textDirection: _dataDirection(value),
            textAlign: theme.strings.isEnglish
                ? pw.TextAlign.right
                : pw.TextAlign.left,
            style: pw.TextStyle(
              color: emphasize ? theme.primary : theme.ink,
              fontWeight: emphasize ? pw.FontWeight.bold : pw.FontWeight.normal,
              fontSize: emphasize ? 12 : 10,
            ),
          ),
        ),
      ],
    ),
  );

  pw.Widget _footer(_PrintTheme theme, SystemSettings settings) {
    final details = [
      if (settings.clubPhone.trim().isNotEmpty) settings.clubPhone.trim(),
      if (settings.clubAddress.trim().isNotEmpty) settings.clubAddress.trim(),
    ].join(' • ');
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(height: 2, color: theme.secondary),
        pw.SizedBox(height: 6),
        pw.Text(
          details.isEmpty
              ? theme.strings.message('documentIssuedBy581636', [AppBrand.name])
              : details,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(color: theme.muted, fontSize: 8),
        ),
      ],
    );
  }

  pw.BoxDecoration _cardDecoration(_PrintTheme theme) => pw.BoxDecoration(
    color: theme.canvas,
    borderRadius: pw.BorderRadius.circular(11),
    border: pw.Border.all(color: theme.border, width: .8),
  );

  String _date(DateTime value, String pattern) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return pattern == 'yyyy/MM/dd'
        ? '${value.year}/$month/$day'
        : '$day/$month/${value.year}';
  }

  String _money(_PrintTheme theme, int minor) => TopGymDisplayFormat.moneyMinor(
    minor,
    locale: theme.strings.isEnglish ? 'en' : 'ar',
    isolate: false,
  );

  String _discount(_PrintTheme theme, Subscription subscription) {
    if (subscription.discountType == null || subscription.discountValue == 0) {
      return theme.strings.message('none87e8e1');
    }
    if (subscription.discountType == 'percent') {
      final amount =
          subscription.originalPriceMinor - subscription.finalPriceMinor;
      return '${subscription.discountValue}% (${_money(theme, amount)})';
    }
    return _money(
      theme,
      subscription.originalPriceMinor - subscription.finalPriceMinor,
    );
  }

  String _subscriptionStatus(_PrintTheme theme, String value) =>
      switch (value) {
        'active' => theme.strings.message('active41b054'),
        'cancelled' => theme.strings.message('cancelled91b1e1'),
        'expired' => theme.strings.message('expireda6ed2a'),
        _ => value,
      };

  String _paymentMethod(_PrintTheme theme, String value) => switch (value) {
    'cash' => theme.strings.message('cashbaaa80'),
    'transfer' => theme.strings.message('transfer0326e4'),
    _ => value,
  };

  String _receiptNumber(String id) =>
      id.length > 12 ? id.substring(0, 12).toUpperCase() : id.toUpperCase();

  pw.TextDirection _dataDirection(String value) =>
      RegExp(r'[\u0621-\u064a]').hasMatch(value)
      ? pw.TextDirection.rtl
      : pw.TextDirection.ltr;

  PdfColor _onColor(PdfColor color) {
    final luminance = .299 * color.red + .587 * color.green + .114 * color.blue;
    return luminance > .62
        ? const PdfColor.fromInt(0xff20232b)
        : PdfColors.white;
  }
}

class _PrintTheme {
  final L10n strings;
  const _PrintTheme({
    required this.strings,
    required this.primary,
    required this.secondary,
    required this.ink,
    required this.muted,
    required this.border,
    required this.canvas,
    required this.textTheme,
    required this.logo,
  });

  final PdfColor primary;
  final PdfColor secondary;
  final PdfColor ink;
  final PdfColor muted;
  final PdfColor border;
  final PdfColor canvas;
  final pw.ThemeData textTheme;
  final pw.MemoryImage logo;
}

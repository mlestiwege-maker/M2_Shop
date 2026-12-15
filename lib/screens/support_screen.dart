import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/support_ticket.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/state_panels.dart';
import 'contact_screen.dart';
import 'login_screen.dart';

/// Customer support: ticket list + thread view with replies.
class SupportScreen extends StatefulWidget {
  const SupportScreen({super.key});

  @override
  State<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends State<SupportScreen> {
  List<SupportTicket> _tickets = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    if (!auth.isAuthenticated) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tickets = await ApiService.instance.fetchSupportTickets(auth.token!);
      if (!mounted) return;
      setState(() {
        _tickets = tickets;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _newTicket() async {
    final auth = context.read<AuthProvider>();
    final subjectController = TextEditingController();
    final messageController = TextEditingController();
    String category = 'order';
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('New support ticket'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: subjectController,
                decoration: const InputDecoration(labelText: 'Subject'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(value: 'order', child: Text('Order & delivery')),
                  DropdownMenuItem(value: 'payment', child: Text('Payment')),
                  DropdownMenuItem(value: 'complaint', child: Text('Complaint')),
                  DropdownMenuItem(value: 'refund', child: Text('Refund')),
                  DropdownMenuItem(value: 'other', child: Text('Other')),
                ],
                onChanged: (v) => setDialogState(() => category = v ?? 'other'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: messageController,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'How can we help?'),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Send')),
          ],
        ),
      ),
    );
    if (!(submitted ?? false) || !mounted) return;
    try {
      await ApiService.instance.createSupportTicket(
        auth.token!,
        subject: subjectController.text.trim(),
        message: messageController.text.trim(),
        category: category,
      );
      await _load();
    } catch (e) {
      await _showError(e);
    }
  }

  Future<void> _showError(Object e) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed: $e')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (!auth.isAuthenticated) {
      return Scaffold(
        appBar: AppBar(title: const Text('Help & Support')),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateCard(
            icon: Icons.support_agent_outlined,
            title: 'Sign in for support',
            subtitle: 'Create tickets and follow replies from our team here.',
            actionLabel: 'Sign in',
            onAction: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const LoginScreen())),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & Support'),
        actions: [
          IconButton(
            tooltip: 'Contact form',
            icon: const Icon(Icons.mail_outline_rounded),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const ContactScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _newTicket,
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.add_rounded, color: Colors.white),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryLight))
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorStateCard(message: _error!, onRetry: _load),
                )
              : _tickets.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(20),
                      child: EmptyStateCard(
                        icon: Icons.support_agent_outlined,
                        title: 'No tickets yet',
                        subtitle:
                            'Tap + to open a support ticket and our team will reply here.',
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.primaryLight,
                      onRefresh: _load,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _tickets.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final ticket = _tickets[index];
                          return Material(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(16),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      _TicketThreadScreen(ticket: ticket),
                                ),
                              ).then((_) => _load()),
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(ticket.subject,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.w700)),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${ticket.category} · ${ticket.replies.length} message(s)',
                                            style: const TextStyle(
                                                color: AppColors.textSecondary,
                                                fontSize: 12.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      ticket.status.replaceAll('_', ' '),
                                      style: TextStyle(
                                        color: ticket.status == 'resolved'
                                            ? AppColors.success
                                            : ticket.status == 'closed'
                                                ? AppColors.textSecondary
                                                : AppColors.warning,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.chevron_right_rounded,
                                        color: AppColors.textSecondary),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}

class _TicketThreadScreen extends StatefulWidget {
  const _TicketThreadScreen({required this.ticket});

  final SupportTicket ticket;

  @override
  State<_TicketThreadScreen> createState() => _TicketThreadScreenState();
}

class _TicketThreadScreenState extends State<_TicketThreadScreen> {
  late SupportTicket _ticket;
  final _replyController = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _ticket = widget.ticket;
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _reply() async {
    final auth = context.read<AuthProvider>();
    final text = _replyController.text.trim();
    if (text.isEmpty || !auth.isAuthenticated) return;
    setState(() => _sending = true);
    try {
      final updated = await ApiService.instance
          .replySupportTicket(auth.token!, _ticket.id, text);
      if (!mounted) return;
      setState(() {
        _ticket = updated;
        _sending = false;
      });
      _replyController.clear();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not send reply: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_ticket.subject)),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _ticket.replies.length,
              itemBuilder: (context, index) {
                final reply = _ticket.replies[index];
                final mine = reply.authorRole == 'customer';
                return Align(
                  alignment:
                      mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 320),
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: mine ? AppColors.primary : AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: mine
                          ? null
                          : Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mine
                              ? 'You'
                              : '${reply.authorName.isNotEmpty ? reply.authorName : 'M2 Support'} (${reply.authorRole})',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: mine
                                ? Colors.white70
                                : AppColors.primaryLight,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(reply.message,
                            style: TextStyle(
                                color: mine ? Colors.white : Colors.white70,
                                height: 1.45)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _replyController,
                      decoration: const InputDecoration(
                        hintText: 'Write a reply...',
                        isDense: true,
                      ),
                      onSubmitted: (_) => _reply(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: _sending ? null : _reply,
                    child: const Text('Send'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:rider_app/features/wallet/presentation/providers/wallet_provider.dart';

class WalletScreen extends ConsumerStatefulWidget {
  const WalletScreen({super.key});

  @override
  ConsumerState<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends ConsumerState<WalletScreen> {
  // Track expanded transactions
  final Set<String> _expandedTransactionIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(walletProvider.notifier).refreshBankDetails();
    });
  }

  void _toggleExpanded(String id) {
    setState(() {
      if (_expandedTransactionIds.contains(id)) {
        _expandedTransactionIds.remove(id);
      } else {
        _expandedTransactionIds.add(id);
      }
    });
  }

  Future<void> _handleWithdraw(BuildContext context, WalletState state) async {
    if (state.bankAccount.isEmpty || state.bankIfsc.isEmpty) {
      // Prompt to go to profile to configure bank details
      showDialog(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Colors.orange),
              SizedBox(width: 8),
              Text('Missing Bank Details'),
            ],
          ),
          content: const Text(
            'To withdraw your earnings, please configure your bank account number and IFSC/routing code in your profile first.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () {
                Navigator.pop(dialogCtx);
                context.push('/profile').then((_) {
                  ref.read(walletProvider.notifier).refreshBankDetails();
                });
              },
              child: const Text('Go to Profile'),
            ),
          ],
        ),
      );
      return;
    }

    // Process withdrawal
    final success = await ref.read(walletProvider.notifier).withdrawFunds();
    if (success && context.mounted) {
      // Show success modal
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (successCtx) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.check_circle, size: 64, color: Colors.green.shade600),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Withdrawal Request Sent!',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  '₹${state.availableBalance.toStringAsFixed(2)} is being transferred to your bank account: ****${state.bankAccount.substring(state.bankAccount.length - 4)}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => Navigator.pop(successCtx),
                    child: const Text('Awesome', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final walletAsync = ref.watch(walletProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Wallet'),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: walletAsync.when(
        data: (state) {
          // Show error banner if available
          if (state.errorMessage != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.errorMessage!),
                  backgroundColor: Colors.red.shade700,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            });
          }

          return Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildBalanceCard(context, state),
                    const SizedBox(height: 32),
                    _buildBankBanner(context, state),
                    const SizedBox(height: 32),
                    const Text(
                      'Earnings & Activity',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                    const SizedBox(height: 16),
                    _buildTransactionList(state.transactions),
                  ],
                ),
              ),
              if (state.isWithdrawing)
                _buildWithdrawingOverlay(),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 16),
              Text('Error: $err', style: const TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBalanceCard(BuildContext context, WalletState state) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green.shade800, Colors.yellow.shade700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.green.shade900.withOpacity(0.15),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Available Balance',
                style: TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w500),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle_outline, color: Colors.white, size: 14),
                    SizedBox(width: 4),
                    Text('Ready to Withdraw', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '₹${state.availableBalance.toStringAsFixed(2)}',
            style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total Withdrawn', style: TextStyle(color: Colors.white60, fontSize: 12)),
                  const SizedBox(height: 2),
                  Text('₹${state.totalWithdrawn.toStringAsFixed(2)}', style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.green.shade800,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 0,
                ),
                onPressed: state.availableBalance > 0 ? () => _handleWithdraw(context, state) : null,
                child: const Row(
                  children: [
                    Icon(Icons.arrow_upward, size: 16),
                    SizedBox(width: 6),
                    Text('Withdraw Payout', style: TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBankBanner(BuildContext context, WalletState state) {
    final hasDetails = state.bankAccount.isNotEmpty && state.bankIfsc.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      padding: const EdgeInsets.all(16.0),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: hasDetails ? Colors.green.shade50 : Colors.orange.shade50,
            child: Icon(
              hasDetails ? Icons.account_balance : Icons.account_balance_outlined,
              color: hasDetails ? Colors.green.shade700 : Colors.orange,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasDetails ? 'Payout Destination' : 'Configure Bank Destination',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  hasDetails
                      ? 'A/C ****${state.bankAccount.substring(state.bankAccount.length - 4)} | IFSC: ${state.bankIfsc.toUpperCase()}'
                      : 'Add your account number and routing info to receive cash.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
            onPressed: () {
              context.push('/profile').then((_) {
                ref.read(walletProvider.notifier).refreshBankDetails();
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionList(List<WalletTransaction> transactions) {
    if (transactions.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(Icons.history_toggle_off, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 12),
            Text('No payout history found', style: TextStyle(color: Colors.grey.shade600)),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: transactions.length,
      itemBuilder: (context, index) {
        final tx = transactions[index];
        final isEarning = tx.type == TransactionType.earning;
        final isExpanded = _expandedTransactionIds.contains(tx.id);

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          clipBehavior: Clip.hardEdge,
          child: Column(
            children: [
              ListTile(
                onTap: isEarning ? () => _toggleExpanded(tx.id) : null,
                leading: CircleAvatar(
                  backgroundColor: isEarning ? Colors.green.shade50 : Colors.red.shade50,
                  child: Icon(
                    isEarning ? Icons.arrow_downward : Icons.arrow_upward,
                    color: isEarning ? Colors.green.shade700 : Colors.red.shade700,
                    size: 20,
                  ),
                ),
                title: Text(
                  tx.title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Text(
                      tx.subtitle,
                      style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat('MMM dd, yyyy • hh:mm a').format(tx.date),
                      style: TextStyle(color: Colors.grey.shade400, fontSize: 10),
                    ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${isEarning ? '+' : '-'}₹${tx.amount.toStringAsFixed(2)}',
                      style: TextStyle(
                        color: isEarning ? Colors.green.shade700 : Colors.red.shade700,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    if (isEarning) ...[
                      const SizedBox(width: 4),
                      Icon(
                        isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                        color: Colors.grey.shade400,
                        size: 20,
                      ),
                    ],
                  ],
                ),
              ),
              if (isEarning && isExpanded)
                _buildBreakdownPanel(tx),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBreakdownPanel(WalletTransaction tx) {
    return Container(
      width: double.infinity,
      color: Colors.grey.shade50,
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Earnings Breakdown', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.green)),
          const SizedBox(height: 12),
          _buildBreakdownRow('Delivery Base Fee', '₹${tx.baseFee?.toStringAsFixed(2) ?? '40.00'}'),
          const SizedBox(height: 8),
          _buildBreakdownRow(
            'Order Commission (10%)',
            '₹${tx.commission?.toStringAsFixed(2) ?? '0.00'}',
            detail: 'on order total ₹${tx.orderTotal?.toStringAsFixed(2) ?? '0.00'}',
          ),
          const Divider(height: 20),
          _buildBreakdownRow(
            'Total Earnings',
            '₹${tx.amount.toStringAsFixed(2)}',
            isTotal: true,
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownRow(String label, String value, {String? detail, bool isTotal = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
                color: isTotal ? Colors.black87 : Colors.grey.shade700,
                fontSize: isTotal ? 13 : 12,
              ),
            ),
            if (detail != null)
              Text(detail, style: TextStyle(color: Colors.grey.shade500, fontSize: 10)),
          ],
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isTotal ? Colors.green.shade800 : Colors.black87,
            fontSize: isTotal ? 14 : 12,
          ),
        ),
      ],
    );
  }

  Widget _buildWithdrawingOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.5),
      child: Center(
        child: Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: Colors.green),
                SizedBox(height: 20),
                Text(
                  'Processing bank transfer...',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                SizedBox(height: 4),
                Text(
                  'Please do not close the app.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

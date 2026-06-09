import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rider_app/features/assignments/presentation/providers/assignments_provider.dart';

enum TransactionType { earning, withdrawal }

class WalletTransaction {
  final String id;
  final String title;
  final String subtitle;
  final double amount;
  final DateTime date;
  final TransactionType type;
  
  // Earning details breakdown
  final double? baseFee;
  final double? commission;
  final double? orderTotal;

  const WalletTransaction({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.date,
    required this.type,
    this.baseFee,
    this.commission,
    this.orderTotal,
  });
}

class WalletState {
  final double availableBalance;
  final double totalWithdrawn;
  final List<WalletTransaction> transactions;
  final bool isWithdrawing;
  final String? errorMessage;
  final String bankAccount;
  final String bankIfsc;

  const WalletState({
    required this.availableBalance,
    required this.totalWithdrawn,
    required this.transactions,
    this.isWithdrawing = false,
    this.errorMessage,
    required this.bankAccount,
    required this.bankIfsc,
  });

  WalletState copyWith({
    double? availableBalance,
    double? totalWithdrawn,
    List<WalletTransaction>? transactions,
    bool? isWithdrawing,
    String? errorMessage,
    bool clearError = false,
    String? bankAccount,
    String? bankIfsc,
  }) {
    return WalletState(
      availableBalance: availableBalance ?? this.availableBalance,
      totalWithdrawn: totalWithdrawn ?? this.totalWithdrawn,
      transactions: transactions ?? this.transactions,
      isWithdrawing: isWithdrawing ?? this.isWithdrawing,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      bankAccount: bankAccount ?? this.bankAccount,
      bankIfsc: bankIfsc ?? this.bankIfsc,
    );
  }
}

class WalletNotifier extends AsyncNotifier<WalletState> {
  @override
  Future<WalletState> build() async {
    // 1. Fetch completed assignments from repository
    final repo = ref.watch(assignmentRepositoryProvider);
    final all = await repo.getAssignments();
    final completed = all.where((a) => a.status.toUpperCase() == 'DELIVERED').toList();

    // 2. Load withdrawal and bank details from SharedPreferences
    final prefs = await SharedPreferences.getInstance();
    final totalWithdrawn = prefs.getDouble('withdrawn_amount') ?? 0.0;
    final bankAccount = prefs.getString('bank_account') ?? '';
    final bankIfsc = prefs.getString('bank_ifsc') ?? '';

    // 3. Compute earnings and build transaction list
    final transactions = <WalletTransaction>[];
    double totalEarnings = 0.0;

    for (final assignment in completed) {
      const baseFee = 40.0;
      final commission = assignment.totalAmount * 0.10;
      final earning = baseFee + commission;
      totalEarnings += earning;

      transactions.add(
        WalletTransaction(
          id: assignment.orderId,
          title: 'Earning: ${assignment.shopName}',
          subtitle: assignment.deliveryAddress,
          amount: earning,
          date: DateTime.now().subtract(const Duration(hours: 4)),
          type: TransactionType.earning,
          baseFee: baseFee,
          commission: commission,
          orderTotal: assignment.totalAmount,
        ),
      );
    }

    // 4. Mock data overlay to ensure visual premium quality for demo
    if (transactions.isEmpty) {
      final mockData = [
        WalletTransaction(
          id: 'mock-1003',
          title: 'Earning: Fresh Mart Shop',
          subtitle: '742 Evergreen Terrace, Springfield',
          amount: 72.50,
          date: DateTime.now().subtract(const Duration(days: 1, hours: 2)),
          type: TransactionType.earning,
          baseFee: 40.0,
          commission: 32.50,
          orderTotal: 325.0,
        ),
        WalletTransaction(
          id: 'mock-1002',
          title: 'Earning: Gourmet Bakery',
          subtitle: '1092 Elm Street, Springfield',
          amount: 54.00,
          date: DateTime.now().subtract(const Duration(days: 2, hours: 5)),
          type: TransactionType.earning,
          baseFee: 40.0,
          commission: 14.00,
          orderTotal: 140.0,
        ),
        WalletTransaction(
          id: 'mock-1001',
          title: 'Earning: Organic Foods',
          subtitle: '555 Maple Avenue, Springfield',
          amount: 65.00,
          date: DateTime.now().subtract(const Duration(days: 3, hours: 1)),
          type: TransactionType.earning,
          baseFee: 40.0,
          commission: 25.00,
          orderTotal: 250.0,
        ),
      ];

      transactions.addAll(mockData);
      for (final t in mockData) {
        totalEarnings += t.amount;
      }
    }

    // Sort transactions by date descending
    transactions.sort((a, b) => b.date.compareTo(a.date));

    // Calculate available balance (total earnings - total withdrawn)
    double availableBalance = totalEarnings - totalWithdrawn;
    if (availableBalance < 0) {
      availableBalance = 0.0;
    }

    // Add withdrawal transaction to history if any occurred
    if (totalWithdrawn > 0.0) {
      transactions.add(
        WalletTransaction(
          id: 'withdrawal-history',
          title: 'Funds Withdrawn to Bank',
          subtitle: 'Transferred to A/C ****${bankAccount.length > 4 ? bankAccount.substring(bankAccount.length - 4) : 'xxxx'}',
          amount: totalWithdrawn,
          date: DateTime.now().subtract(const Duration(hours: 1)),
          type: TransactionType.withdrawal,
        ),
      );
    }

    // Sort again
    transactions.sort((a, b) => b.date.compareTo(a.date));

    return WalletState(
      availableBalance: availableBalance,
      totalWithdrawn: totalWithdrawn,
      transactions: transactions,
      bankAccount: bankAccount,
      bankIfsc: bankIfsc,
    );
  }

  /// Simulates withdrawing available funds to bank
  Future<bool> withdrawFunds() async {
    final currentVal = state.value;
    if (currentVal == null) return false;

    if (currentVal.availableBalance <= 0) {
      state = AsyncData(currentVal.copyWith(errorMessage: 'No funds available to withdraw.'));
      return false;
    }

    if (currentVal.bankAccount.isEmpty || currentVal.bankIfsc.isEmpty) {
      state = AsyncData(currentVal.copyWith(errorMessage: 'Please configure your bank details in Profile first.'));
      return false;
    }

    state = AsyncData(currentVal.copyWith(isWithdrawing: true, clearError: true));

    // Simulate secure network transaction delay (1.5 seconds)
    await Future.delayed(const Duration(milliseconds: 1500));

    final newWithdrawn = currentVal.totalWithdrawn + currentVal.availableBalance;
    final withdrawnAmount = currentVal.availableBalance;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('withdrawn_amount', newWithdrawn);

      final newTransactions = List<WalletTransaction>.from(currentVal.transactions);
      newTransactions.add(
        WalletTransaction(
          id: 'withdrawal-${DateTime.now().millisecondsSinceEpoch}',
          title: 'Funds Withdrawn to Bank',
          subtitle: 'Transferred to A/C ****${currentVal.bankAccount.length > 4 ? currentVal.bankAccount.substring(currentVal.bankAccount.length - 4) : 'xxxx'}',
          amount: withdrawnAmount,
          date: DateTime.now(),
          type: TransactionType.withdrawal,
        ),
      );
      
      newTransactions.sort((a, b) => b.date.compareTo(a.date));

      state = AsyncData(
        currentVal.copyWith(
          availableBalance: 0.0,
          totalWithdrawn: newWithdrawn,
          transactions: newTransactions,
          isWithdrawing: false,
        ),
      );
      return true;
    } catch (e) {
      state = AsyncData(
        currentVal.copyWith(
          isWithdrawing: false,
          errorMessage: 'Failed to process withdrawal: $e',
        ),
      );
      return false;
    }
  }

  /// Refreshes bank details from SharedPreferences
  Future<void> refreshBankDetails() async {
    final currentVal = state.value;
    if (currentVal == null) return;

    final prefs = await SharedPreferences.getInstance();
    final bankAccount = prefs.getString('bank_account') ?? '';
    final bankIfsc = prefs.getString('bank_ifsc') ?? '';

    state = AsyncData(
      currentVal.copyWith(
        bankAccount: bankAccount,
        bankIfsc: bankIfsc,
      ),
    );
  }
}

final walletProvider = AsyncNotifierProvider<WalletNotifier, WalletState>(WalletNotifier.new);

import 'dart:async';
import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as sqflite_ffi;
import 'package:sqflite_sqlcipher/sqflite.dart';
import 'security_key_service.dart';

class DbHelper {
    static Database? _database;
    static Future<Database>? _initFuture;
    static bool _useIsolatedConnection = false;
    static bool _ffiInitialized = false;

    static bool get _usesFfi => Platform.isWindows || Platform.isLinux;

    /// Call with `true` inside background isolates (e.g. WorkManager) so the
    /// worker opens an independent native SQLCipher handle (`singleInstance: false`)
    /// and closing it never closes the foreground UI isolate's shared handle.
    static void setIsolatedMode(bool isolated) {
        _useIsolatedConnection = isolated;
    }

    static Future<Database> get database async {
        if (_database != null && _database!.isOpen) {
            try {
                // Verify native handle wasn't closed by another isolate or hot-restart
                await _database!.rawQuery('SELECT 1');
                return _database!;
            } catch (_) {
                _database = null;
            }
        }
        // Coalesce concurrent callers so openDatabase is never invoked in parallel
        _initFuture ??= _initDatabase().then((db) {
            _database = db;
            return db;
        }).whenComplete(() {
            _initFuture = null;
        });
        return await _initFuture!;
    }

    /// Explicitly closes the database connection and releases all file locks.
    /// Safe for background isolates when [setIsolatedMode(true)] is active.
    static Future<void> close() async {
        _initFuture = null;
        if (_database != null) {
            try {
                if (_database!.isOpen) {
                    await _database!.close();
                }
            } catch (_) {}
            _database = null;
        }
    }

    static Future<Database> _openEncryptedDatabase(
        String path,
        String password, {
        required bool singleInstance,
    }) async {
        return await openDatabase(
            path,
            password: password,
            version: 9,
            singleInstance: singleInstance,
            onConfigure: (db) async {
                // Wait up to 10 seconds for locks to clear instead of throwing SQLiteDatabaseLockedException (code 5)
                try {
                    await db.execute('PRAGMA busy_timeout = 10000');
                } catch (_) {}
                try {
                    await db.execute('PRAGMA foreign_keys = ON');
                } catch (_) {}
            },
            onCreate: _onCreate,
            onUpgrade: _onUpgrade,
            onOpen: (db) async {
                // Write-Ahead Logging allows concurrent readers and writers between foreground and background isolates
                try {
                    await db.execute('PRAGMA journal_mode = WAL');
                } catch (_) {}
            },
        );
    }

    static Future<Database> _openFfiDatabase(String path) async {
        if (!_ffiInitialized) {
            sqflite_ffi.sqfliteFfiInit();
            _ffiInitialized = true;
        }
        return await sqflite_ffi.databaseFactoryFfi.openDatabase(
            path,
            options: sqflite_ffi.OpenDatabaseOptions(
                version: 9,
                onConfigure: (db) async {
                    try {
                        await db.execute('PRAGMA busy_timeout = 10000');
                    } catch (_) {}
                    try {
                        await db.execute('PRAGMA foreign_keys = ON');
                    } catch (_) {}
                },
                onCreate: _onCreate,
                onUpgrade: _onUpgrade,
                onOpen: (db) async {
                    try {
                        await db.execute('PRAGMA journal_mode = WAL');
                    } catch (_) {}
                },
            ),
        );
    }

    static Future<Database> _initDatabase() async {
        if (_usesFfi) {
            final appDir = await getApplicationSupportDirectory();
            final path = join(appDir.path, 'finex.db');
            final db = await _openFfiDatabase(path);
            await db.rawQuery('SELECT count(*) FROM sqlite_master');
            return db;
        }

        final dbPath = await getDatabasesPath();
        final path = join(dbPath, 'finex.db');
        final encryptionKey = await SecurityKeyService.getDatabaseEncryptionKey();

        // Retry loop for transient lock/busy/closed conditions
        Object? lastError;
        for (int attempt = 0; attempt < 5; attempt++) {
            try {
                // Background isolates always use singleInstance: false;
                // foreground falls back to singleInstance: false on retry to self-heal stale native handles.
                final useSingleInstance = !_useIsolatedConnection && attempt < 2;
                final db = await _openEncryptedDatabase(
                    path,
                    encryptionKey,
                    singleInstance: useSingleInstance,
                );
                // Verify access
                await db.rawQuery('SELECT count(*) FROM sqlite_master');
                return db;
            } catch (e) {
                lastError = e;
                _database = null;
                if (attempt < 4) {
                    await Future.delayed(Duration(milliseconds: 200 * (attempt + 1)));
                }
            }
        }

        // If after 5 attempts it still fails, throw the actual underlying error
        throw lastError ?? Exception('Failed to initialize database after retry attempts');
    }

  static Future<void> _onCreate(Database db, int version) async {
    // Accounts Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS accounts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        balance REAL NOT NULL,
        type TEXT NOT NULL,
        color INTEGER NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0,
        is_system INTEGER NOT NULL DEFAULT 0,
        credit_limit REAL NOT NULL DEFAULT 0.0,
        statement_day INTEGER,
        due_day INTEGER
      )
    ''');

    // Categories Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        icon INTEGER NOT NULL,
        budget REAL NOT NULL,
        spent REAL NOT NULL,
        color INTEGER NOT NULL,
        category_type TEXT NOT NULL,
        parent_id TEXT,
        is_essential INTEGER NOT NULL DEFAULT 1,
        is_default INTEGER NOT NULL DEFAULT 0,
        is_system INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (parent_id) REFERENCES categories (id) ON DELETE SET NULL
      )
    ''');

    // Transactions Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transactions (
        id TEXT PRIMARY KEY,
        flow_direction TEXT NOT NULL,
        transaction_type TEXT NOT NULL,
        amount REAL NOT NULL,
        category_id TEXT,
        account_id TEXT NOT NULL,
        transfer_target_account_id TEXT,
        base_currency_amount REAL NOT NULL,
        exchange_rate REAL NOT NULL,
        timestamp TEXT NOT NULL,
        description TEXT,
        is_tax_deductible INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE SET NULL,
        FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE CASCADE,
        FOREIGN KEY (transfer_target_account_id) REFERENCES accounts (id) ON DELETE SET NULL
      )
    ''');

    // Transaction Splits Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transaction_splits (
        id TEXT PRIMARY KEY,
        transaction_id TEXT NOT NULL,
        category_id TEXT NOT NULL,
        amount REAL NOT NULL,
        flow_direction TEXT NOT NULL,
        description TEXT,
        FOREIGN KEY (transaction_id) REFERENCES transactions (id) ON DELETE CASCADE,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE CASCADE
      )
    ''');

    // Scheduled Payments Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS scheduled_payments (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        category_id TEXT NOT NULL,
        account_id TEXT NOT NULL,
        frequency TEXT NOT NULL,
        hour INTEGER NOT NULL DEFAULT 12,
        minute INTEGER NOT NULL DEFAULT 0,
        day_of_month INTEGER,
        month_of_year INTEGER,
        day_of_year INTEGER,
        is_auto_deduct INTEGER NOT NULL DEFAULT 1,
        notify_on_deduct INTEGER NOT NULL DEFAULT 1,
        is_active INTEGER NOT NULL DEFAULT 1,
        last_processed_at TEXT,
        next_due_at TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE CASCADE,
        FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE CASCADE
      )
    ''');

    // Pending Payment Actions Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS pending_payment_actions (
        id TEXT PRIMARY KEY,
        schedule_id TEXT NOT NULL,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        category_id TEXT NOT NULL,
        account_id TEXT NOT NULL,
        frequency TEXT NOT NULL,
        due_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'PENDING',
        created_at TEXT NOT NULL,
        FOREIGN KEY (schedule_id) REFERENCES scheduled_payments (id) ON DELETE CASCADE
      )
    ''');

    await _createIndexes(db);
  }

  static Future<void> _createIndexes(Database db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_timestamp ON transactions(timestamp DESC)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_account_id ON transactions(account_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_category_id ON transactions(category_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_transactions_flow_timestamp ON transactions(flow_direction, timestamp)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_splits_transaction_id ON transaction_splits(transaction_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_pending_actions_status_due ON pending_payment_actions(status, due_date)',
    );
  }

  static Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // 1. Upgrade categories table to contain category_type and parent_id columns
      await db.execute("ALTER TABLE categories ADD COLUMN category_type TEXT NOT NULL DEFAULT 'EXPENSE'");
      await db.execute("ALTER TABLE categories ADD COLUMN parent_id TEXT REFERENCES categories(id) ON DELETE SET NULL");

      // 2. Create transactions table
      await db.execute('''
        CREATE TABLE IF NOT EXISTS transactions (
          id TEXT PRIMARY KEY,
          flow_direction TEXT NOT NULL,
          transaction_type TEXT NOT NULL,
          amount REAL NOT NULL,
          category_id TEXT,
          account_id TEXT NOT NULL,
          transfer_target_account_id TEXT,
          base_currency_amount REAL NOT NULL,
          exchange_rate REAL NOT NULL,
          timestamp TEXT NOT NULL,
          description TEXT,
          is_tax_deductible INTEGER NOT NULL DEFAULT 0,
          FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE SET NULL,
          FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE CASCADE,
          FOREIGN KEY (transfer_target_account_id) REFERENCES accounts (id) ON DELETE SET NULL
        )
      ''');

      // 3. Create transaction_splits table
      await db.execute('''
        CREATE TABLE IF NOT EXISTS transaction_splits (
          id TEXT PRIMARY KEY,
          transaction_id TEXT NOT NULL,
          category_id TEXT NOT NULL,
          amount REAL NOT NULL,
          flow_direction TEXT NOT NULL,
          description TEXT,
          FOREIGN KEY (transaction_id) REFERENCES transactions (id) ON DELETE CASCADE,
          FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE CASCADE
        )
      ''');
    }

    if (oldVersion < 3) {
      await db.execute("ALTER TABLE categories ADD COLUMN is_essential INTEGER NOT NULL DEFAULT 1");
      await db.execute("ALTER TABLE categories ADD COLUMN is_default INTEGER NOT NULL DEFAULT 0");
    }

    if (oldVersion < 4) {
      await db.execute("ALTER TABLE accounts ADD COLUMN is_default INTEGER NOT NULL DEFAULT 0");
    }

    if (oldVersion < 5) {
      await db.execute("ALTER TABLE accounts ADD COLUMN is_system INTEGER NOT NULL DEFAULT 0");
      await db.execute("ALTER TABLE categories ADD COLUMN is_system INTEGER NOT NULL DEFAULT 0");
    }

    if (oldVersion < 6) {
      try {
        await db.execute("ALTER TABLE transactions ADD COLUMN is_tax_deductible INTEGER NOT NULL DEFAULT 0");
      } catch (_) {
        // Column might already exist
      }
    }

    if (oldVersion < 7) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS scheduled_payments (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          amount REAL NOT NULL,
          category_id TEXT NOT NULL,
          account_id TEXT NOT NULL,
          frequency TEXT NOT NULL,
          hour INTEGER NOT NULL DEFAULT 12,
          minute INTEGER NOT NULL DEFAULT 0,
          day_of_month INTEGER,
          month_of_year INTEGER,
          day_of_year INTEGER,
          is_auto_deduct INTEGER NOT NULL DEFAULT 1,
          notify_on_deduct INTEGER NOT NULL DEFAULT 1,
          is_active INTEGER NOT NULL DEFAULT 1,
          last_processed_at TEXT,
          next_due_at TEXT NOT NULL,
          created_at TEXT NOT NULL,
          FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE CASCADE,
          FOREIGN KEY (account_id) REFERENCES accounts (id) ON DELETE CASCADE
        )
      ''');

      await db.execute('''
        CREATE TABLE IF NOT EXISTS pending_payment_actions (
          id TEXT PRIMARY KEY,
          schedule_id TEXT NOT NULL,
          title TEXT NOT NULL,
          amount REAL NOT NULL,
          category_id TEXT NOT NULL,
          account_id TEXT NOT NULL,
          frequency TEXT NOT NULL,
          due_date TEXT NOT NULL,
          status TEXT NOT NULL DEFAULT 'PENDING',
          created_at TEXT NOT NULL,
          FOREIGN KEY (schedule_id) REFERENCES scheduled_payments (id) ON DELETE CASCADE
        )
      ''');
    }

    if (oldVersion < 8) {
      try {
        await db.execute(
          'ALTER TABLE accounts ADD COLUMN credit_limit REAL NOT NULL DEFAULT 0.0',
        );
      } catch (_) {}
      try {
        await db.execute(
          'ALTER TABLE accounts ADD COLUMN statement_day INTEGER',
        );
      } catch (_) {}
      try {
        await db.execute(
          'ALTER TABLE accounts ADD COLUMN due_day INTEGER',
        );
      } catch (_) {}
    }

    if (oldVersion < 9) {
      await _createIndexes(db);
    }
  }

  // --- Accounts Queries ---

  static Future<List<Map<String, dynamic>>> getAccounts() async {
    final db = await database;
    return await db.query('accounts');
  }

  static Future<void> insertAccount(Map<String, dynamic> account) async {
    final db = await database;
    await db.insert(
      'accounts',
      account,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> updateAccount(String id, Map<String, dynamic> data) async {
    final db = await database;
    await db.update(
      'accounts',
      data,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> setDefaultAccount(String id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update('accounts', {'is_default': 0});
      await txn.update('accounts', {'is_default': 1}, where: 'id = ?', whereArgs: [id]);
    });
  }

  static Future<void> deleteAccount(String id) async {
    final db = await database;
    await db.delete(
      'accounts',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // --- Categories Queries ---

  static Future<List<Map<String, dynamic>>> getCategories() async {
    final db = await database;
    return await db.query('categories');
  }

  static Future<List<Map<String, dynamic>>> getCategoriesByType(String type) async {
    final db = await database;
    return await db.query(
      'categories',
      where: 'category_type = ?',
      whereArgs: [type],
    );
  }

  static Future<void> insertCategory(Map<String, dynamic> category) async {
    final db = await database;
    await db.insert(
      'categories',
      category,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> updateCategory(String id, Map<String, dynamic> data) async {
    final db = await database;
    await db.update(
      'categories',
      data,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> clearDefaultCategory(String categoryType) async {
    final db = await database;
    await db.update(
      'categories',
      {'is_default': 0},
      where: 'category_type = ?',
      whereArgs: [categoryType],
    );
  }

  static Future<void> deleteCategory(String id) async {
    final db = await database;
    await db.delete(
      'categories',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // --- Transactions & Splits Queries (With Balance Reconciliation) ---

  static Future<List<Map<String, dynamic>>> getTransactions() async {
    final db = await database;
    return await db.query('transactions', orderBy: 'timestamp DESC');
  }

  static Future<List<Map<String, dynamic>>> getTransactionSplits(String txId) async {
    final db = await database;
    return await db.query(
      'transaction_splits',
      where: 'transaction_id = ?',
      whereArgs: [txId],
    );
  }

  static Future<List<Map<String, dynamic>>> getAllTransactionSplits() async {
    final db = await database;
    return await db.query('transaction_splits');
  }

  static Future<void> insertTransactionWithReconciliation(
    Map<String, dynamic> tx,
    List<Map<String, dynamic>> splits,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      // 1. Insert parent transaction
      await txn.insert('transactions', tx, conflictAlgorithm: ConflictAlgorithm.replace);

      // 2. Insert splits. If empty, create default split referencing parent category
      if (splits.isEmpty) {
        final categoryId = tx['category_id'];
        if (categoryId != null) {
          await txn.insert('transaction_splits', {
            'id': '${tx['id']}_default_split',
            'transaction_id': tx['id'],
            'category_id': categoryId,
            'amount': tx['amount'],
            'flow_direction': tx['flow_direction'],
            'description': tx['description'],
          });
        }
      } else {
        for (var split in splits) {
          await txn.insert('transaction_splits', split, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }

      // 3. Reconcile base account balances
      final direction = tx['flow_direction'] as String;
      final amount = tx['amount'] as double;
      final accountId = tx['account_id'] as String;

      if (direction == 'INFLOW') {
        await txn.rawUpdate(
          'UPDATE accounts SET balance = balance + ? WHERE id = ?',
          [amount, accountId],
        );
      } else if (direction == 'OUTFLOW') {
        await txn.rawUpdate(
          'UPDATE accounts SET balance = balance - ? WHERE id = ?',
          [amount, accountId],
        );
      } else if (direction == 'TRANSFER') {
        final targetAccountId = tx['transfer_target_account_id'] as String?;
        if (targetAccountId == null) {
          throw ArgumentError('Transfer target account ID is required for transfer flows.');
        }
        // Deduct from source account
        await txn.rawUpdate(
          'UPDATE accounts SET balance = balance - ? WHERE id = ?',
          [amount, accountId],
        );
        // Deposit to target account
        await txn.rawUpdate(
          'UPDATE accounts SET balance = balance + ? WHERE id = ?',
          [amount, targetAccountId],
        );
      }
    });
  }

  static Future<void> deleteTransactionWithReconciliation(String txId) async {
    final db = await database;
    await db.transaction((txn) async {
      // 1. Fetch transaction record to get reconciliation details
      final List<Map<String, dynamic>> txList = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [txId],
      );
      if (txList.isEmpty) return;

      final tx = txList.first;
      final direction = tx['flow_direction'] as String;
      final amount = tx['amount'] as double;
      final accountId = tx['account_id'] as String;

      // 2. Revert account balance changes
      if (direction == 'INFLOW') {
        await txn.rawUpdate(
          'UPDATE accounts SET balance = balance - ? WHERE id = ?',
          [amount, accountId],
        );
      } else if (direction == 'OUTFLOW') {
        await txn.rawUpdate(
          'UPDATE accounts SET balance = balance + ? WHERE id = ?',
          [amount, accountId],
        );
      } else if (direction == 'TRANSFER') {
        final targetAccountId = tx['transfer_target_account_id'] as String?;
        if (targetAccountId != null) {
          // Revert: Source gets back, target loses deposit
          await txn.rawUpdate(
            'UPDATE accounts SET balance = balance + ? WHERE id = ?',
            [amount, accountId],
          );
          await txn.rawUpdate(
            'UPDATE accounts SET balance = balance - ? WHERE id = ?',
            [amount, targetAccountId],
          );
        }
      }

      // 3. Delete parent transaction (cascades to splits)
      await txn.delete(
        'transactions',
        where: 'id = ?',
        whereArgs: [txId],
      );
    });
  }

  static Future<void> updateTransactionWithReconciliation(
    Map<String, dynamic> tx,
    List<Map<String, dynamic>> splits,
  ) async {
    final db = await database;
    final txId = tx['id'] as String;

    await db.transaction((txn) async {
      // 1. Fetch existing record to revert its prior balance effect
      final existingList = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: [txId],
      );

      if (existingList.isNotEmpty) {
        final oldTx = existingList.first;
        final oldDirection = oldTx['flow_direction'] as String;
        final oldAmount = (oldTx['amount'] as num).toDouble();
        final oldAccountId = oldTx['account_id'] as String;

        if (oldDirection == 'INFLOW') {
          await txn.rawUpdate(
            'UPDATE accounts SET balance = balance - ? WHERE id = ?',
            [oldAmount, oldAccountId],
          );
        } else if (oldDirection == 'OUTFLOW') {
          await txn.rawUpdate(
            'UPDATE accounts SET balance = balance + ? WHERE id = ?',
            [oldAmount, oldAccountId],
          );
        } else if (oldDirection == 'TRANSFER') {
          final oldTargetId = oldTx['transfer_target_account_id'] as String?;
          if (oldTargetId != null) {
            await txn.rawUpdate(
              'UPDATE accounts SET balance = balance + ? WHERE id = ?',
              [oldAmount, oldAccountId],
            );
            await txn.rawUpdate(
              'UPDATE accounts SET balance = balance - ? WHERE id = ?',
              [oldAmount, oldTargetId],
            );
          }
        }
      }

      // 2. Replace transaction record and splits
      await txn.delete('transaction_splits', where: 'transaction_id = ?', whereArgs: [txId]);
      await txn.insert('transactions', tx, conflictAlgorithm: ConflictAlgorithm.replace);

      if (splits.isEmpty) {
        final categoryId = tx['category_id'];
        if (categoryId != null) {
          await txn.insert('transaction_splits', {
            'id': '${txId}_default_split',
            'transaction_id': txId,
            'category_id': categoryId,
            'amount': tx['amount'],
            'flow_direction': tx['flow_direction'],
            'description': tx['description'],
          });
        }
      } else {
        for (final split in splits) {
          await txn.insert('transaction_splits', split, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }

      // 3. Apply new transaction's balance effect
      final newDirection = tx['flow_direction'] as String;
      final newAmount = (tx['amount'] as num).toDouble();
      final newAccountId = tx['account_id'] as String;

      if (newDirection == 'INFLOW') {
        await txn.rawUpdate(
          'UPDATE accounts SET balance = balance + ? WHERE id = ?',
          [newAmount, newAccountId],
        );
      } else if (newDirection == 'OUTFLOW') {
        await txn.rawUpdate(
          'UPDATE accounts SET balance = balance - ? WHERE id = ?',
          [newAmount, newAccountId],
        );
      } else if (newDirection == 'TRANSFER') {
        final newTargetId = tx['transfer_target_account_id'] as String?;
        if (newTargetId == null) {
          throw ArgumentError('Transfer target account ID is required for transfer flows.');
        }
        await txn.rawUpdate(
          'UPDATE accounts SET balance = balance - ? WHERE id = ?',
          [newAmount, newAccountId],
        );
        await txn.rawUpdate(
          'UPDATE accounts SET balance = balance + ? WHERE id = ?',
          [newAmount, newTargetId],
        );
      }
    });
  }

  // --- Analytics Queries ---

  static Future<double> getNetCashFlow(String startTime, String endTime) async {
    final db = await database;

    final inflowResult = await db.rawQuery(
      "SELECT SUM(amount) as total FROM transactions WHERE flow_direction = 'INFLOW' AND timestamp BETWEEN ? AND ?",
      [startTime, endTime],
    );
    final double inflow = (inflowResult.first['total'] as num?)?.toDouble() ?? 0.0;

    final outflowResult = await db.rawQuery(
      "SELECT SUM(amount) as total FROM transactions WHERE flow_direction = 'OUTFLOW' AND timestamp BETWEEN ? AND ?",
      [startTime, endTime],
    );
    final double outflow = (outflowResult.first['total'] as num?)?.toDouble() ?? 0.0;

    return inflow - outflow;
  }

  static Future<List<Map<String, dynamic>>> getCategoryBreakdown(String startTime, String endTime) async {
    final db = await database;

    return await db.rawQuery('''
      SELECT 
        c.id as category_id,
        c.name as category_name,
        c.color as category_color,
        c.icon as category_icon,
        c.category_type as category_type,
        SUM(ts.amount) as total_amount
      FROM transaction_splits ts
      JOIN transactions t ON ts.transaction_id = t.id
      JOIN categories c ON ts.category_id = c.id
      WHERE t.timestamp BETWEEN ? AND ? AND t.flow_direction != 'TRANSFER'
      GROUP BY c.id
      ORDER BY total_amount DESC
    ''', [startTime, endTime]);
  }

  // --- Scheduled Payments Queries ---

  static Future<List<Map<String, dynamic>>> getScheduledPayments() async {
    final db = await database;
    return await db.query('scheduled_payments', orderBy: 'created_at DESC');
  }

  static Future<void> insertScheduledPayment(Map<String, dynamic> schedule) async {
    final db = await database;
    await db.insert(
      'scheduled_payments',
      schedule,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> updateScheduledPayment(String id, Map<String, dynamic> data) async {
    final db = await database;
    await db.update(
      'scheduled_payments',
      data,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> deleteScheduledPayment(String id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('pending_payment_actions', where: 'schedule_id = ?', whereArgs: [id]);
      await txn.delete('scheduled_payments', where: 'id = ?', whereArgs: [id]);
    });
  }

  static Future<void> updateScheduleNextDue(String id, String nextDueAt, String? lastProcessedAt) async {
    final db = await database;
    final Map<String, dynamic> updateData = {'next_due_at': nextDueAt};
    if (lastProcessedAt != null) {
      updateData['last_processed_at'] = lastProcessedAt;
    }
    await db.update(
      'scheduled_payments',
      updateData,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // --- Pending Payment Actions Queries ---

  static Future<List<Map<String, dynamic>>> getPendingPaymentActions() async {
    final db = await database;
    return await db.query(
      'pending_payment_actions',
      where: 'status = ?',
      whereArgs: ['PENDING'],
      orderBy: 'due_date ASC',
    );
  }

  static Future<void> insertPendingPaymentAction(Map<String, dynamic> action) async {
    final db = await database;
    await db.insert(
      'pending_payment_actions',
      action,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> updatePendingPaymentActionStatus(String id, String status) async {
    final db = await database;
    await db.update(
      'pending_payment_actions',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> deletePendingPaymentAction(String id) async {
    final db = await database;
    await db.delete(
      'pending_payment_actions',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // --- Backup & Restore Helpers ---

  static Future<Map<String, dynamic>> exportAllData() async {
    final db = await database;
    final accounts = await db.query('accounts');
    final categories = await db.query('categories');
    final transactions = await db.query('transactions');
    final transactionSplits = await db.query('transaction_splits');
    final scheduledPayments = await db.query('scheduled_payments');
    final pendingPaymentActions = await db.query('pending_payment_actions');

    return {
      'schema_version': 9,
      'exported_at': DateTime.now().toIso8601String(),
      'accounts': accounts,
      'categories': categories,
      'transactions': transactions,
      'transaction_splits': transactionSplits,
      'scheduled_payments': scheduledPayments,
      'pending_payment_actions': pendingPaymentActions,
    };
  }

  static Future<Set<String>> _getTableColumns(
    DatabaseExecutor db,
    String table,
  ) async {
    final info = await db.rawQuery('PRAGMA table_info($table)');
    return info.map((row) => row['name'] as String).toSet();
  }

  static Map<String, dynamic> _filterRowColumns(
    Map<String, dynamic> row,
    Set<String> validColumns,
  ) {
    final filtered = <String, dynamic>{};
    for (final entry in row.entries) {
      if (validColumns.contains(entry.key)) {
        filtered[entry.key] = entry.value;
      }
    }
    return filtered;
  }

  static Future<void> restoreAllData(Map<String, dynamic> data) async {
    const tableOrder = [
      'accounts',
      'categories',
      'transactions',
      'transaction_splits',
      'scheduled_payments',
      'pending_payment_actions',
    ];

    // Pre-wipe validation: ensure archive actually contains valid fineX table lists
    final hasCoreTable = data['accounts'] is List ||
        data['categories'] is List ||
        data['transactions'] is List;
    if (!hasCoreTable) {
      throw const FormatException(
        'Invalid backup archive: missing core vault tables.',
      );
    }
    for (final table in tableOrder) {
      final raw = data[table];
      if (raw != null && raw is! List) {
        throw FormatException('Invalid backup archive: "$table" is malformed.');
      }
    }

    final db = await database;

    await db.execute('PRAGMA foreign_keys = OFF');
    try {
      await db.transaction((txn) async {
        // Cache live column schemas so backups from older/newer versions never fail
        final columnsByTable = <String, Set<String>>{};
        for (final table in tableOrder) {
          columnsByTable[table] = await _getTableColumns(txn, table);
        }

        await txn.delete('pending_payment_actions');
        await txn.delete('scheduled_payments');
        await txn.delete('transaction_splits');
        await txn.delete('transactions');
        await txn.delete('categories');
        await txn.delete('accounts');

        for (final table in tableOrder) {
          final rows = data[table] as List<dynamic>?;
          if (rows == null) continue;
          final validCols = columnsByTable[table]!;
          for (final item in rows) {
            if (item is! Map) continue;
            final filtered = _filterRowColumns(
              Map<String, dynamic>.from(item),
              validCols,
            );
            if (filtered.isEmpty) continue;
            await txn.insert(
              table,
              filtered,
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      });
    } finally {
      await db.execute('PRAGMA foreign_keys = ON');
    }
  }

  static Future<void> clearAllTables() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('pending_payment_actions');
      await txn.delete('scheduled_payments');
      await txn.delete('transaction_splits');
      await txn.delete('transactions');
      await txn.delete('categories');
      await txn.delete('accounts');
    });
  }
}

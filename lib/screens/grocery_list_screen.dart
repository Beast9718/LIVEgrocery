import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class GroceryListScreen extends StatefulWidget {
  final String householdId;

  const GroceryListScreen({super.key, required this.householdId});

  @override
  State<GroceryListScreen> createState() => _GroceryListScreenState();
}

class _GroceryListScreenState extends State<GroceryListScreen> {
  final _itemController = TextEditingController();
  final _client = Supabase.instance.client;
  String _householdName = 'Our Household';
  bool _isLoadingName = true;
  bool _isAdding = false;
  final Set<String> _deletedItemIds = {};
  final Set<String> _togglingItemIds = {};

  // Stream is initialized once in initState, not in build()
  late final Stream<List<Map<String, dynamic>>> _itemsStream;

  @override
  void initState() {
    super.initState();
    _itemsStream = _client
        .from('grocery_items')
        .stream(primaryKey: ['id'])
        .eq('household_id', widget.householdId)
        .order('created_at', ascending: true);
    _fetchHouseholdDetails();
  }

  @override
  void dispose() {
    _itemController.dispose();
    super.dispose();
  }

  Future<void> _fetchHouseholdDetails() async {
    try {
      final response = await _client
          .from('households')
          .select('name')
          .eq('id', widget.householdId)
          .maybeSingle();

      if (response != null && mounted) {
        setState(() {
          _householdName = response['name'] as String;
          _isLoadingName = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _householdName = 'Our Household';
          _isLoadingName = false;
        });
      }
    }
  }

  Future<void> _addGroceryItem() async {
    if (_isAdding) return;

    final name = _itemController.text.trim();
    if (name.isEmpty) return;

    _itemController.clear();
    FocusScope.of(context).unfocus();

    setState(() {
      _isAdding = true;
    });

    try {
      final userId = _client.auth.currentUser?.id;
      await _client.from('grocery_items').insert({
        'name': name,
        'household_id': widget.householdId,
        'created_by': userId,
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add item: $error'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isAdding = false;
        });
      }
    }
  }

  Future<void> _toggleItemState(String itemId, bool currentVal) async {
    if (_togglingItemIds.contains(itemId)) return;

    setState(() {
      _togglingItemIds.add(itemId);
    });

    try {
      await _client
          .from('grocery_items')
          .update({'is_bought': !currentVal})
          .eq('id', itemId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update item: $error'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _togglingItemIds.remove(itemId);
        });
      }
    }
  }

  Future<void> _deleteItem(String itemId) async {
    // Optimistically hide the item immediately
    if (_deletedItemIds.contains(itemId)) return;
    setState(() {
      _deletedItemIds.add(itemId);
    });

    try {
      await _client.from('grocery_items').delete().eq('id', itemId);
    } catch (error) {
      // Restore item if delete failed
      if (mounted) {
        setState(() {
          _deletedItemIds.remove(itemId);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete item: $error'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _leaveHousehold() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF15102A),
        title: const Text('Leave Household?', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Are you sure you want to leave this household?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white38)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('Leave'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) return;
      await _client.from('profiles').update({'household_id': null}).eq('id', userId);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to leave household: $error'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Future<void> _signOut() async {
    await _client.auth.signOut();
  }

  void _copyInviteCode() {
    Clipboard.setData(ClipboardData(text: widget.householdId));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Household code copied to clipboard!'),
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.deepPurpleAccent,
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F0C20),
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _householdName,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            if (_isLoadingName)
              const SizedBox(
                height: 2,
                width: 100,
                child: LinearProgressIndicator(color: Colors.deepPurpleAccent),
              )
            else
              Text(
                'Shared Grocery List',
                style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.5)),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.exit_to_app, color: Colors.white70),
            tooltip: 'Leave Household',
            onPressed: _leaveHousehold,
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white70),
            tooltip: 'Log Out',
            onPressed: _signOut,
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0F0C20), Color(0xFF15102A), Color(0xFF1A1A2E)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          children: [
            // Invite Code Banner
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Row(
                children: [
                  Icon(Icons.share_outlined, color: Colors.deepPurpleAccent[100], size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Invite family with household code:',
                          style: TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.householdId,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                            fontFamily: 'monospace',
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: _copyInviteCode,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.copy, size: 16, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),

            // Grocery List Stream
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: _itemsStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Text(
                          'Error loading items: ${snapshot.error}\n\nMake sure Realtime is enabled for grocery_items in Supabase.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    );
                  }

                  if (!snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.deepPurpleAccent),
                    );
                  }

                  // Filter out optimistically deleted items
                  final items = snapshot.data!
                      .where((item) => !_deletedItemIds.contains(item['id'] as String))
                      .toList();

                  if (items.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.shopping_bag_outlined,
                              size: 64, color: Colors.white.withOpacity(0.2)),
                          const SizedBox(height: 16),
                          Text('Your grocery list is empty!',
                              style: TextStyle(
                                  fontSize: 16, color: Colors.white.withOpacity(0.5))),
                          const SizedBox(height: 4),
                          Text('Add items below and watch them update live.',
                              style: TextStyle(
                                  fontSize: 13, color: Colors.white.withOpacity(0.35))),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final id = item['id'] as String;
                      final name = item['name'] as String;
                      final isBought = item['is_bought'] as bool;
                      final isToggling = _togglingItemIds.contains(id);

                      return Dismissible(
                        key: Key(id),
                        direction: DismissDirection.endToStart,
                        confirmDismiss: (direction) async {
                          await _deleteItem(id);
                          return false; // Dismissible handles itself; optimistic hide already done
                        },
                        background: Container(
                          margin: const EdgeInsets.symmetric(vertical: 6),
                          padding: const EdgeInsets.only(right: 20),
                          alignment: Alignment.centerRight,
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
                          ),
                          child: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        ),
                        child: AnimatedOpacity(
                          opacity: isToggling ? 0.6 : 1.0,
                          duration: const Duration(milliseconds: 200),
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              color: isBought
                                  ? Colors.white.withOpacity(0.02)
                                  : Colors.white.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isBought
                                    ? Colors.white.withOpacity(0.05)
                                    : Colors.white.withOpacity(0.12),
                              ),
                            ),
                            child: ListTile(
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              leading: GestureDetector(
                                onTap: isToggling ? null : () => _toggleItemState(id, isBought),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isBought
                                          ? Colors.deepPurpleAccent
                                          : Colors.white30,
                                      width: 2,
                                    ),
                                    color: isBought
                                        ? Colors.deepPurpleAccent.withOpacity(0.2)
                                        : Colors.transparent,
                                  ),
                                  child: Icon(
                                    Icons.check,
                                    size: 16,
                                    color: isBought
                                        ? Colors.deepPurpleAccent
                                        : Colors.transparent,
                                  ),
                                ),
                              ),
                              title: Text(
                                name,
                                style: TextStyle(
                                  fontSize: 16,
                                  color: isBought ? Colors.white38 : Colors.white,
                                  decoration:
                                      isBought ? TextDecoration.lineThrough : null,
                                  fontWeight:
                                      isBought ? FontWeight.normal : FontWeight.w500,
                                ),
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 20, color: Colors.white38),
                                onPressed: () => _deleteItem(id),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            // Item Input Box
            Container(
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 24, top: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F0C20),
                border: Border(top: BorderSide(color: Colors.white.withOpacity(0.05))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withOpacity(0.1)),
                      ),
                      child: TextField(
                        controller: _itemController,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          hintText: 'Add new item (e.g. Milk, Apples)...',
                          hintStyle: TextStyle(color: Colors.white30, fontSize: 14),
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border: InputBorder.none,
                        ),
                        onSubmitted: (_) => _addGroceryItem(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Colors.deepPurpleAccent, Colors.purpleAccent],
                      ),
                    ),
                    child: _isAdding
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            ),
                          )
                        : IconButton(
                            icon: const Icon(Icons.add, color: Colors.white),
                            onPressed: _addGroceryItem,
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
}

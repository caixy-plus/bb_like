import 'package:flutter/material.dart';
import 'settings_screen.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  int _selectedNavIndex = 0;
  final TextEditingController _inputController = TextEditingController();

  final List<Map<String, dynamic>> _navItems = [
    {'icon': Icons.chat_bubble_outline, 'label': '问元宝'},
    {'icon': Icons.all_inclusive, 'label': '派'},
    {'icon': Icons.auto_awesome, 'label': '创作'},
    {'icon': Icons.person_outline, 'label': '我们'},
  ];

  final List<String> _chatHistory = [
    '个人APP备案类型说明',
    '咳嗽痰色红白差异与就医建议',
    '500克咖啡豆可冲手冲杯数',
    'Homebrew上架方式及步骤',
    'DeepSeek-V4-Pro多模态支持...',
    '249美元折合人民币换算',
    '翻译CLAUDE.md文件内容',
    '英国保号电话卡购买推荐',
    '进程单实例实现方法',
    '银黄滴丸的服用方法',
  ];

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F6F1),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F6F1),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, color: Colors.black87),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '元宝',
              style: TextStyle(
                color: Colors.black87,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '深度思考',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 13,
                    fontWeight: FontWeight.normal,
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 14,
                  color: Colors.grey[600],
                ),
              ],
            ),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.volume_off_outlined, color: Colors.black87),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.phone_outlined, color: Colors.black87),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(Icons.square_outlined, color: Colors.black87),
            onPressed: () {},
          ),
        ],
      ),
      drawer: _buildDrawer(),
      body: Column(
        children: [
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    'Hi, (ノ๑`ȏ´๑)',
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w500,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '我是元宝，聊天、写作、搜索都在行，助你灵感无限',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ),
          _buildInputBar(),
          _buildBottomNav(),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      backgroundColor: Colors.white,
      width: MediaQuery.of(context).size.width * 0.82,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Text(
                    '元宝',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.search, color: Colors.black54),
                    onPressed: () {},
                  ),
                  IconButton(
                    icon: const Icon(Icons.settings_outlined, color: Colors.black54),
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SettingsScreen()),
                      );
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.add_comment_outlined, size: 18),
                label: const Text('新建对话'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.black87,
                  side: BorderSide(color: Colors.grey[300]!),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  minimumSize: const Size(double.infinity, 44),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                '分组',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[500],
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.add, color: Colors.black54),
              title: const Text('创建分组'),
              minLeadingWidth: 24,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              onTap: () {},
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Text(
                    '本周',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[500],
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.sort, size: 18, color: Colors.grey[500]),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: _chatHistory.length,
                itemBuilder: (context, index) {
                  return ListTile(
                    title: Text(
                      _chatHistory[index],
                      style: const TextStyle(fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    onTap: () {},
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          const Icon(Icons.camera_alt_outlined, color: Colors.black54),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _inputController,
              decoration: const InputDecoration(
                hintText: '发消息或按住说话...',
                hintStyle: TextStyle(color: Colors.black38),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          const SizedBox(width: 10),
          const Icon(Icons.keyboard_voice_outlined, color: Colors.black54),
          const SizedBox(width: 14),
          const Icon(Icons.add, color: Colors.black54),
        ],
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      color: const Color(0xFFF7F6F1),
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(_navItems.length, (index) {
          final isSelected = _selectedNavIndex == index;
          return GestureDetector(
            onTap: () => setState(() => _selectedNavIndex = index),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFF7A6454) : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _navItems[index]['icon'] as IconData,
                    color: isSelected ? Colors.white : Colors.black54,
                    size: 22,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _navItems[index]['label'] as String,
                  style: TextStyle(
                    fontSize: 11,
                    color: isSelected ? const Color(0xFF7A6454) : Colors.black54,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

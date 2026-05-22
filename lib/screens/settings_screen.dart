import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F6F1),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F6F1),
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          '设置',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: ListView(
        children: [
          _buildProfileRow(),
          const SizedBox(height: 12),
          _buildSectionHeader('外观与显示'),
          _buildArrowRow('深浅模式', trailing: '跟随系统'),
          _buildThemeRow(),
          _buildArrowRow('字号设置'),
          const SizedBox(height: 12),
          _buildSectionHeader('语言与音色'),
          _buildArrowRow('语言设置', trailing: '跟随系统'),
          _buildArrowRow('朗读设置', trailing: '已关闭 自动朗读'),
          const SizedBox(height: 12),
          _buildSectionHeader('其他设置'),
          _buildArrowRow('个性化'),
          _buildArrowRow('消息通知'),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildProfileRow() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          ClipOval(
            child: Container(
              width: 48,
              height: 48,
              color: const Color(0xFFE8E0D5),
              child: Image.network(
                'https://api.dicebear.com/7.x/notionists/svg?seed=anime',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const Icon(
                  Icons.person,
                  size: 28,
                  color: Colors.brown,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Text(
            '(ノ๑`ȏ´๑)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            width: 18,
            height: 18,
            decoration: const BoxDecoration(
              color: Color(0xFFD0C8C0),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.diamond,
              size: 10,
              color: Colors.white,
            ),
          ),
          const Spacer(),
          const Icon(Icons.chevron_right, color: Colors.black38),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, top: 8, bottom: 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          color: Colors.grey[500],
        ),
      ),
    );
  }

  Widget _buildArrowRow(String title, {String? trailing}) {
    return Container(
      color: Colors.white,
      child: ListTile(
        title: Text(
          title,
          style: const TextStyle(fontSize: 15),
        ),
        trailing: trailing != null
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    trailing,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right, color: Colors.black38),
                ],
              )
            : const Icon(Icons.chevron_right, color: Colors.black38),
        onTap: () {},
      ),
    );
  }

  Widget _buildThemeRow() {
    return Container(
      color: Colors.white,
      child: ListTile(
        title: const Text(
          '主题色',
          style: TextStyle(fontSize: 15),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: const BoxDecoration(
                color: Color(0xFF8B6F5C),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '默认',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down, color: Colors.black38),
          ],
        ),
        onTap: () {},
      ),
    );
  }
}

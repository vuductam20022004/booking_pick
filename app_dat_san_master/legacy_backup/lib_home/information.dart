

import 'package:flutter/material.dart';

class ProfileScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Image.asset(
          'assets/images/logo.png',  // Thay bằng logo của bạn
          height: 40,
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundImage: AssetImage('assets/images/avatar.jpg'), // Thay bằng ảnh đại diện
                ),
                SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vũ Đức Tâm',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      children: [
                        Icon(Icons.email, color: Colors.grey, size: 16),
                        SizedBox(width: 4),
                        Text('ductamyenphucnamdinh@gmail.com'),
                      ],
                    ),
                    Row(
                      children: [
                        Icon(Icons.phone, color: Colors.grey, size: 16),
                        SizedBox(width: 4),
                        Text('0333101956'),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                ProfileMenuItem(icon: Icons.settings, text: "Thông tin cá nhân"),
                ProfileMenuItem(icon: Icons.mail, text: "Hộp thư"),
                ProfileMenuItem(icon: Icons.group, text: "Danh sách bạn bè"),
                ProfileMenuItem(icon: Icons.crop, text: "Thành viên sân"),
                ProfileMenuItem(icon: Icons.notifications, text: "Quản lý thông báo"),
                ProfileMenuItem(icon: Icons.support_agent, text: "Liên hệ hỗ trợ"),
                SizedBox(height: 30),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.red.shade100, // Màu nền đỏ nhạt
                      borderRadius: BorderRadius.circular(20),
                    ),

                    child: TextButton(
                      onPressed: () {
                        // Xử lý đăng xuất
                      },
                      child: Text(
                        "Đăng xuất",
                        style: TextStyle(color: Colors.red, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileMenuItem extends StatelessWidget {
  final IconData icon;
  final String text;

  ProfileMenuItem({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: Colors.teal),
      title: Text(text),
      trailing: Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
      onTap: () {
        // Xử lý sự kiện chuyển trang
      },
    );
  }
}

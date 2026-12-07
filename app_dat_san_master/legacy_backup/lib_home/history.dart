

import 'package:flutter/material.dart';


class BookingHistoryScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text("Lịch sử đặt sân"),
          // backgroundColor: Colors.teal,
          leading: IconButton(
            icon: Icon(Icons.arrow_back),
            onPressed: () {
              // Navigator.pop(context); // quay lai man hinh truoc do
            },
          ),
          actions: [IconButton(icon: Icon(Icons.search), onPressed: () {})],
          bottom: TabBar(
            labelColor: Colors.teal,
            unselectedLabelColor: Colors.black,
            indicatorColor: Colors.teal,
            tabs: [
              Tab(icon: Icon(Icons.map), text: "LS Đặt"),
              Tab(icon: Icon(Icons.event), text: "Sự kiện"),
              Tab(icon: Icon(Icons.group), text: "Giao hữu"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            BookingList(),
            Center(child: Text("Sự kiện")),
            Center(child: Text("Giao hữu")),
          ],
        ),

      ),
    );
  }
}

class BookingList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.all(10),
      children: [
        BookingCard(
          title: "Sunrise Pickleball Club",
          date: "05-03-2025",
          details: "- Tennis V1: 22:00-22:30 | 65.000 VND\n- Tennis A4: 22:30-23:00 | 45.000 VND",
          address: "Ngõ 210, đường 208, tổ 1, thị trấn An Dương, Hải Phòng",
          status: "Check-in!",
        ),
        BookingCard(
          title: "Sunrise Pickleball Club",
          date: "05-03-2025",
          details: "- Tennis A3: 21:30-23:00 | 135.000 VND",
          address: "Ngõ 210, đường 208, tổ 1, thị trấn An Dương, Hải Phòng",
          status: "Đã hủy",
        ),
        BookingCard(
          title: "Giao Lưu Pickleball",
          date: "08-03-2025",
          details: "15h30-18h30 | 1 Vé",
          address: "Ngõ 210, đường 208, tổ 1, thị trấn An Dương, Hải Phòng",
        ),
      ],
    );
  }
}

class BookingCard extends StatelessWidget {
  final String title;
  final String date;
  final String details;
  final String address;
  final String? status;

  BookingCard({
    required this.title,
    required this.date,
    required this.details,
    required this.address,
    this.status,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            SizedBox(height: 4),
            Text("Ngày: ${date}", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
            SizedBox(height: 4),
            Text(details),
            SizedBox(height: 4),
            Text("Địa chỉ: ${address}", style: TextStyle(fontSize: 12, color: Colors.grey)),
            if (status != null)
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  status!,
                  style: TextStyle(fontSize: 12, color: status == "Đã hủy" ? Colors.red : Colors.green),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:app_dat_san_master/home/detail.dart';

class BookingScreen extends StatelessWidget {
  final List<Map<String, dynamic>> courts = [
    {
      "image": "assets/images/court1.jpg",
      "name": "Sân Pickleball Mái Che",
      "address": "129 Trương Định, Hai Bà Trưng...",
      "distance": "565 m",
    },
    {
      "image": "assets/images/court2.jpg",
      "name": "Sân Pickleball Mái Che",
      "address": "Ngách 85 Ngõ 129 Trương Định...",
      "distance": "629 m",
    },
    {
      "image": "assets/images/court3.jpg",
      "name": "Sân Cầu Lông 41 Phương Liệt",
      "address": "41 Phương Liệt, Thanh Xuân...",
      "distance": "872 m",
    },

  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            /// Thanh tìm kiếm
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(30),
                ),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: "Tìm kiếm",
                    prefixIcon: Icon(Icons.search, color: Colors.grey),
                    suffixIcon: Icon(Icons.tune, color: Colors.grey),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(10),
                  ),
                ),
              ),
            ),

            /// Danh sách sân theo dạng lưới
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.builder(
                  physics: BouncingScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2, // Hiển thị 2 cột
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.2,
                  ),
                  itemCount: courts.length,
                  itemBuilder: (context, index) {
                    return CourtCard(court: courts[index]);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Widget hiển thị thông tin từng sân
class CourtCard extends StatelessWidget {
  final Map<String, dynamic> court;
  CourtCard({required this.court});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Colors.grey.withOpacity(0.2), blurRadius: 5),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// Hình ảnh sân
          ClipRRect(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(12),
              topRight: Radius.circular(12),
            ),
            child: Stack(
              children: [
                Image.asset(
                  court["image"],
                  width: double.infinity,
                  height: 80,
                  fit: BoxFit.cover,
                ),
                /// Khoảng cách (Góc trên phải)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green[800],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      court["distance"],
                      style: TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),

          /// Thông tin sân
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  court["name"],
                  style:
                  TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  court["address"],
                  style:
                  TextStyle(fontSize: 12, color: Colors.grey),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                /// Xếp hạng (5 sao)
                Row(
                  children: List.generate(5, (index) {
                    return Icon(Icons.star, color: Colors.orange, size: 14);
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

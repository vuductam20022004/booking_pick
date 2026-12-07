import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:app_dat_san_master/home/orderdetail.dart';

class CourtDetailScreen extends StatelessWidget {
final Map<String, dynamic> court;
final List<String> imageUrls = [
  "https://cdn-media.sforum.vn/storage/app/media/wp-content/uploads/2024/02/hinh-anh-que-huong-viet-nam-thumbnail.jpg",
  "https://cdn-media.sforum.vn/storage/app/media/wp-content/uploads/2024/02/hinh-anh-que-huong-viet-nam-thumbnail.jpg",
  "https://cdn-media.sforum.vn/storage/app/media/wp-content/uploads/2024/02/hinh-anh-que-huong-viet-nam-thumbnail.jpg",
  "https://cdn-media.sforum.vn/storage/app/media/wp-content/uploads/2024/02/hinh-anh-que-huong-viet-nam-thumbnail.jpg",
];
CourtDetailScreen({required this.court});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hình ảnh sân
            Stack(
              children: [
                Image.network(
                  "https://cdn-media.sforum.vn/storage/app/media/wp-content/uploads/2024/02/hinh-anh-que-huong-viet-nam-thumbnail.jpg", // Thay bằng URL thật
                  width: double.infinity,
                  height: 250,
                  fit: BoxFit.cover,
                ),
                Positioned(
                  top: 40,
                  left: 16,
                  child: CircleAvatar(
                    backgroundColor: Colors.black45,
                    child: IconButton(
                      icon: Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () {
                        Navigator.pop(context);
                      },
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tên sân và đánh giá
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Sunrise Pickleball Club",
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      ElevatedButton(
                        onPressed: () {},
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                        child: Text("Bảng giá"),
                      ),
                    ],
                  ),
                  SizedBox(height: 5),
                  Row(
                    children: [
                      RatingBarIndicator(
                        rating: 4.5,
                        itemBuilder: (context, index) => Icon(Icons.star, color: Colors.amber),
                        itemCount: 5,
                        itemSize: 20.0,
                      ),
                      SizedBox(width: 5),
                      Text("(12 lượt đánh giá)", style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                  SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.location_on, color: Colors.green),
                      SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          "Ngõ 210, đường 208, tổ 1, thị trấn An Dương, Hải Phòng",
                          style: TextStyle(color: Colors.blue, fontSize: 16),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10),
                  Text("Giờ mở cửa: 05:00 - 23:00", style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 10),
                  Text(
                    "Sân Sunrise Pickleball Club. Nếu bạn cần đặt lịch cố định vui lòng liên hệ: 0906.062.992 để được hỗ trợ.",
                    style: TextStyle(color: Colors.grey),
                  ),
                  SizedBox(height: 10),
                  Divider(),

                  // Tiện ích
                  Text("Tiện ích", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 10),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _buildFacilityItem("Chỗ để ôtô"),
                      _buildFacilityItem("Hướng dẫn viên"),
                      _buildFacilityItem("Cho thuê vợt, bóng"),
                      _buildFacilityItem("Đồ ăn nhẹ"),
                      _buildFacilityItem("Thuê giày, quần áo"),
                      _buildFacilityItem("Sân trong nhà"),
                      _buildFacilityItem("Massage"),
                    ],
                  ),
                  SizedBox(height: 10),

                  // Hình ảnh sân
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: imageUrls.map((url) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Image.network(url, width: 250),
                        );
                      }).toList(),
                    ),
                  ),


                  SizedBox(height: 10),
                  Divider(),

                  // Đánh giá
                  Text("Đánh giá", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 10),
                  ListTile(
                    leading: CircleAvatar(backgroundImage: NetworkImage("https://example.com/user1.jpg")),
                    title: Text("Lan Huong", style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text("ok la"),
                    trailing: RatingBarIndicator(
                      rating: 5,
                      itemBuilder: (context, index) => Icon(Icons.star, color: Colors.amber),
                      itemCount: 5,
                      itemSize: 20.0,
                    ),
                  ),
                  SizedBox(height: 10),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ElevatedButton(
          onPressed: () {
            Navigator.push(context,
                MaterialPageRoute(builder: (context) => DatLichScreen() ));
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.teal,
            minimumSize: Size(double.infinity, 50),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
          ),
          child: Text("Đặt sân ngay", style: TextStyle(fontSize: 18, color: Colors.white)),
        ),
      ),
    );
  }

  Widget _buildFacilityItem(String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle, color: Colors.green, size: 20),
        SizedBox(width: 5),
        Text(text),
      ],
    );
  }
}


// class CourtDetailScreen extends StatelessWidget {
//   final Map<String, dynamic> court;
//
//   CourtDetailScreen({required this.court});
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(title: Text(court["name"])),
//       body: Column(
//         children: [
//           Image.asset(court["image"], fit: BoxFit.cover),
//           Padding(
//             padding: const EdgeInsets.all(16.0),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   court["name"],
//                   style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
//                 ),
//                 Text(
//                   court["address"],
//                   style: TextStyle(fontSize: 16, color: Colors.grey),
//                 ),
//                 Row(
//                   children: [
//                     Icon(Icons.star, color: Colors.orange),
//                     Text(" ${court["rating"]}", style: TextStyle(fontSize: 16)),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }


import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:app_dat_san_master/home/detail.dart';
import 'package:app_dat_san_master/service/SanApiService.dart';


class HomeScreen1 extends StatefulWidget {
  @override
  _HomeScreen1State createState() => _HomeScreen1State();
}

class _HomeScreen1State extends State<HomeScreen1> {
  final List<Map<String, dynamic>> menuItems = [
    {"icon": "assets/icons/map.svg", "label": "Bản đồ"},
    {"icon": "assets/icons/court.svg", "label": "Đặt sân"},
    {"icon": "assets/icons/ticket.svg", "label": "Giao hữu"},
    {"icon": "assets/icons/tournament.svg", "label": "Giải đấu"},
    // {"icon": "assets/icons/community.svg", "label": "Cộng đồng"},
  ];

  // final List<Map<String, dynamic>> featuredCourts = [
  //   {
  //     "image": "assets/images/court1.jpg",
  //     "name": "Sunrise Pickleball Club",
  //     "address": "Ngõ 210, đường 208, tổ 1, thị trấn...",
  //     "rating": 4.6,
  //   },

  List<dynamic> featuredCourts = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchCourts();
  }

  Future<void> fetchCourts() async {
    try {
      final data = await SanApiService().fetchDanhSachSan();// Gọi API
      setState(() {
        print("vuductam");
        print(data);
        featuredCourts = data;
        isLoading = false;
      });
    } catch (e) {
      print("Lỗi khi tải dữ liệu sân: $e");
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body:SingleChildScrollView(
          child: Stack(
            children: [
              /// Ảnh nền phía trên
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 300,
                child: Image.asset(
                  "assets/images/background.jpg",
                  fit: BoxFit.cover,
                ),
              ),

              Column(
                children: [
                  /// AppBar tùy chỉnh
                  Padding(
                    padding: EdgeInsets.only(top: 50, left: 16, right: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Image.asset("assets/images/logo.png", height: 40),
                        Row(
                          children: [
                            IconButton(
                              icon: Icon(Icons.notifications, color: Colors.black),
                              onPressed: () {},
                            ),
                            IconButton(
                              icon: Icon(Icons.chat_bubble_outline, color: Colors.black),
                              onPressed: () {},
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 20),

                  /// Thanh tìm kiếm
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.8),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: TextField(
                        decoration: InputDecoration(
                          hintText: "Tìm kiếm",
                          prefixIcon: Icon(Icons.search),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(10),
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: 20),

                  /// Menu Items
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: menuItems.map((item) {
                        return Column(
                          children: [
                            CircleAvatar(
                              backgroundColor: Colors.white.withOpacity(0.8),
                              radius: 25,
                              child: SvgPicture.asset(item["icon"], height: 25),
                            ),
                            SizedBox(height: 5),
                            Text(item["label"], style: TextStyle(color: Colors.green,
                                fontWeight: FontWeight.bold )),

                          ],
                        );
                      }).toList(),
                    ),
                  ),

                  SizedBox(height: 50),

                  /// Tiêu đề "Sân Thi Đấu Nổi Bật"
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("SÂN THI ĐẤU NỔI BẬT",
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        Text("Xem thêm", style: TextStyle(color: Colors.blue)),
                      ],
                    ),
                  ),
                  SizedBox(height: 30),
                  /// Danh sách sân thi đấu nổi bật

                  Container(
                  height: 200,
                  child: isLoading
                      ? Center(child: CircularProgressIndicator())
                      : ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: featuredCourts.length,
                    itemBuilder: (context, index) {
                      return CourtItem(court: featuredCourts[index]);
                    },
                  ),
                )
                ],
              ),
            ],
          )
      ),
    );
  }
}
/// Widget hiển thị 1 sân
class CourtItem extends StatelessWidget {
  final Map<String, dynamic> court;
  const CourtItem({required this.court});
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CourtDetailScreen(court: court),
          ),
        );
      },
      child: Container(
        width: 250,
        margin: EdgeInsets.only(left: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          image: DecorationImage(
            // image: AssetImage(court["images"]),
            image: AssetImage("assets/images/background.jpg"),
            fit: BoxFit.cover,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              bottom: 20,
              left: 10,
              child: Container(
                padding: EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(court["nameSan"],
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    Text(court["diaChi"],
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                    Row(
                      children: [
                        Icon(Icons.star, color: Colors.orange, size: 16),
                        Text(" ${court["rating"]}", style: TextStyle(fontSize: 12)),
                      ],
                    )
                  ],
                ),
              ),
            )
          ],
        ),
      ),
    );
  }
}







// import 'package:flutter/material.dart';
// import 'package:flutter_svg/svg.dart';
// import 'package:app_dat_san_master/home/detail.dart';
// import 'package:app_dat_san_master/service/SanApiService.dart';
//
// class HomeScreen1 extends StatefulWidget {
//   @override
//   _HomeScreen1State createState() => _HomeScreen1State();
// }
//
// class _HomeScreen1State extends State<HomeScreen1> {
//   final List<Map<String, dynamic>> menuItems = [
//     {"icon": "assets/icons/map.svg", "label": "Bản đồ"},
//     {"icon": "assets/icons/court.svg", "label": "Đặt sân"},
//     {"icon": "assets/icons/ticket.svg", "label": "Giao hữu"},
//     {"icon": "assets/icons/tournament.svg", "label": "Giải đấu"},
//   ];
//
//   List<dynamic> featuredCourts = [];
//   bool isLoading = true;
//
//   @override
//   void initState() {
//     super.initState();
//     fetchCourts();
//   }
//
//   Future<void> fetchCourts() async {
//     try {
//       final data = await SanApiService().fetchDanhSachSan();// Gọi API
//       setState(() {
//         featuredCourts = data;
//         isLoading = false;
//       });
//     } catch (e) {
//       print("Lỗi khi tải dữ liệu sân: $e");
//       setState(() => isLoading = false);
//     }
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       body: SingleChildScrollView(
//         child: Column(
//           children: [
//             /// Ảnh nền + AppBar
//             Container(
//               height: 300,
//               decoration: BoxDecoration(
//                 image: DecorationImage(
//                   image: AssetImage("assets/images/background.jpg"),
//                   fit: BoxFit.cover,
//                 ),
//               ),
//               child: Padding(
//                 padding: EdgeInsets.only(top: 50, left: 16, right: 16),
//                 child: Row(
//                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                   children: [
//                     Image.asset("assets/images/logo.png", height: 40),
//                     Row(
//                       children: [
//                         IconButton(
//                           icon: Icon(Icons.notifications, color: Colors.black),
//                           onPressed: () {},
//                         ),
//                         IconButton(
//                           icon: Icon(Icons.chat_bubble_outline, color: Colors.black),
//                           onPressed: () {},
//                         ),
//                       ],
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//
//             SizedBox(height: 20),
//
//             /// Thanh tìm kiếm
//             Padding(
//               padding: const EdgeInsets.symmetric(horizontal: 16.0),
//               child: Container(
//                 decoration: BoxDecoration(
//                   color: Colors.white.withOpacity(0.8),
//                   borderRadius: BorderRadius.circular(30),
//                 ),
//                 child: TextField(
//                   decoration: InputDecoration(
//                     hintText: "Tìm kiếm",
//                     prefixIcon: Icon(Icons.search),
//                     border: InputBorder.none,
//                     contentPadding: EdgeInsets.all(10),
//                   ),
//                 ),
//               ),
//             ),
//
//             SizedBox(height: 20),
//
//             /// Menu items
//             Padding(
//               padding: const EdgeInsets.symmetric(horizontal: 16.0),
//               child: Row(
//                 mainAxisAlignment: MainAxisAlignment.spaceEvenly,
//                 children: menuItems.map((item) {
//                   return Column(
//                     children: [
//                       CircleAvatar(
//                         backgroundColor: Colors.white.withOpacity(0.8),
//                         radius: 25,
//                         child: SvgPicture.asset(item["icon"], height: 25),
//                       ),
//                       SizedBox(height: 5),
//                       Text(
//                         item["label"],
//                         style: TextStyle(
//                           color: Colors.green,
//                           fontWeight: FontWeight.bold,
//                         ),
//                       ),
//                     ],
//                   );
//                 }).toList(),
//               ),
//             ),
//
//             SizedBox(height: 40),
//
//             /// Tiêu đề + nút xem thêm
//             Padding(
//               padding: const EdgeInsets.symmetric(horizontal: 16.0),
//               child: Row(
//                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                 children: [
//                   Text("SÂN THI ĐẤU NỔI BẬT",
//                       style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
//                   Text("Xem thêm", style: TextStyle(color: Colors.blue)),
//                 ],
//               ),
//             ),
//
//             SizedBox(height: 20),
//
//             /// Danh sách sân thi đấu nổi bật
//             Container(
//               height: 200,
//               child: isLoading
//                   ? Center(child: CircularProgressIndicator())
//                   : ListView.builder(
//                 scrollDirection: Axis.horizontal,
//                 itemCount: featuredCourts.length,
//                 itemBuilder: (context, index) {
//                   return CourtItem(court: featuredCourts[index]);
//                 },
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
//
// /// Widget hiển thị 1 sân
// class CourtItem extends StatelessWidget {
//   final Map<String, dynamic> court;
//
//   const CourtItem({required this.court});
//
//   @override
//   Widget build(BuildContext context) {
//     return GestureDetector(
//       onTap: () {
//         Navigator.push(
//           context,
//           MaterialPageRoute(
//             builder: (context) => CourtDetailScreen(court: court),
//           ),
//         );
//       },
//       child: Container(
//         width: 250,
//         margin: EdgeInsets.only(left: 16),
//         decoration: BoxDecoration(
//           borderRadius: BorderRadius.circular(12),
//           image: DecorationImage(
//             image: AssetImage(court["images"]),
//             fit: BoxFit.cover,
//           ),
//         ),
//         child: Stack(
//           children: [
//             Positioned(
//               bottom: 20,
//               left: 10,
//               child: Container(
//                 padding: EdgeInsets.all(10),
//                 decoration: BoxDecoration(
//                   color: Colors.white,
//                   borderRadius: BorderRadius.circular(10),
//                 ),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Text(court["nameSan"],
//                         style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
//                     Text(court["diaChi"],
//                         style: TextStyle(fontSize: 12, color: Colors.grey)),
//                     Row(
//                       children: [
//                         Icon(Icons.star, color: Colors.orange, size: 16),
//                         Text(" ${court["rating"]}", style: TextStyle(fontSize: 12)),
//                       ],
//                     )
//                   ],
//                 ),
//               ),
//             )
//           ],
//         ),
//       ),
//     );
//   }
// }

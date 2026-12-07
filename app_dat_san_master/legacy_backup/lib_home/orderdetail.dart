import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DatLichScreen extends StatefulWidget {
  const DatLichScreen({Key? key}) : super(key: key);

  @override
  DatLichScreenState createState() => DatLichScreenState();
}

class DatLichScreenState extends State<DatLichScreen> {
  final List<String> courts = [
    'Tennis A1', 'Tennis A2', 'Tennis A3', 'Tennis A4',
    'Tennis V1', 'Tennis V2', 'Tennis V3', 'Tennis V4',
  ];

  final List<String> timeSlots = List.generate(37, (index) {
    final hour = 5 + index ~/ 2;
    final minute = index % 2 == 0 ? '00' : '30';
    return '${hour.toString().padLeft(2, '0')}:$minute';
  });

  DateTime selectedDate = DateTime.now();
  List<List<int>> slotStatus = List.generate(8, (_) => List.generate(37, (_) => 0));

  Set<Offset> selectedSlots = {};

  double getPricePerSlot(int row, int col) {
    // Giá tuỳ theo sân, giờ... tuỳ ý bạn. Ở đây mình gán cứng 40.000đ/slot (30 phút)
    return 40000;
  }

  Color getSlotColor(int row, int col, int status) {
    if (selectedSlots.contains(Offset(row.toDouble(), col.toDouble()))) {
      return Colors.blueAccent;
    }
    switch (status) {
      case 1:
        return Colors.red;
      case 2:
        return Colors.grey;
      default:
        return Colors.white;
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime.now().subtract(Duration(days: 365)),
      lastDate: DateTime.now().add(Duration(days: 365)),
    );
    if (picked != null && picked != selectedDate) {
      setState(() {
        selectedDate = picked;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    int totalMinutes = selectedSlots.length * 30;
    double totalCost = selectedSlots.fold(0, (sum, slot) => sum + getPricePerSlot(slot.dx.toInt(), slot.dy.toInt()));

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Text('Đặt lịch'),
        leading: IconButton(
          icon: Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pop(context);
          },
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
            ),
          ),


          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegend(Colors.white, 'Trống'),
              _buildLegend(Colors.red, 'Đã đặt'),
              _buildLegend(Colors.grey, 'Tạm đóng'),
              _buildLegend(Colors.blueAccent, 'Đã chọn'),
            ],
          ),
          SizedBox(height: 8),
          Row(
            children: [
              IconButton(
                icon: Icon(Icons.calendar_today),
                onPressed: () => _selectDate(context),
              ),
              SizedBox(width: 4), // thu hẹp khoảng cách tại đây
              Text(DateFormat('dd-MM-yyyy').format(selectedDate)),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                child: DataTable(
                  headingRowHeight: 40,
                  dataRowMinHeight: 40,
                  dataRowMaxHeight: 40,
                  columns: [
                    DataColumn(label: Text('')),
                    ...timeSlots.map((time) => DataColumn(label: Text(time))).toList(),
                  ],
                  rows: List.generate(courts.length, (i) {
                    return DataRow(cells: [
                      DataCell(Text(courts[i])),
                      ...List.generate(timeSlots.length, (j) {
                        return DataCell(
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  final pos = Offset(i.toDouble(), j.toDouble());
                                  if (selectedSlots.contains(pos)) {
                                    selectedSlots.remove(pos); // Nếu đã chọn thì hủy chọn
                                  } else {
                                    selectedSlots.add(pos); // Nếu chưa chọn thì chọn
                                  }
                                });
                              },
                              child: Container(
                                width: 40,
                                height: 30,
                                color: getSlotColor(i, j, slotStatus[i][j]),
                              ),
                            )

                        );
                      })
                    ]);
                  }),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Thời gian: ${totalMinutes ~/ 60}h${totalMinutes % 60}"),
                SizedBox(height: 4),
                Text("Tổng tiền: ${NumberFormat.currency(locale: 'vi_VN', symbol: 'đ').format(totalCost)}",
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.only(bottom: 20, left: 16, right: 16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {},
                child: Text('Tiếp theo'),
              ),
            ),
          ),

        ],
      ),
    );
  }

  Widget _buildLegend(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 20,
          height: 20,
          color: color,
          margin: EdgeInsets.symmetric(horizontal: 5),
        ),
        Text(label),
        SizedBox(width: 10),
      ],
    );
  }
}

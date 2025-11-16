import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class DateScrollWidget extends StatefulWidget {
  final Function(String) onDateSelected;
  const DateScrollWidget({super.key, required this.onDateSelected});

  @override
  DateScrollWidgetState createState() => DateScrollWidgetState();
}

class DateScrollWidgetState extends State<DateScrollWidget>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  int selectedIndex = 3; // Default to today (middle of the list)

  List<Map<String, String>> getDateRange(int pastDays, int futureDays) {
    List<Map<String, String>> dateList = [];

    for (int i = -pastDays; i <= futureDays; i++) {
      DateTime date = DateTime.now().add(Duration(days: i));

      // Match React exactly: "Mon", "Mar 3", "2024-03-10"
      String day = DateFormat('EEE').format(date); // "Mon", "Tue" etc.
      String formattedDate = DateFormat('MMM d').format(date); // "Mar 3"
      String fullDate = DateFormat('yyyy-MM-dd').format(date); // "2024-03-10"

      dateList.add({
        "day": day,
        "date": formattedDate,
        "fullDate": fullDate, // This matches React's date format for API calls
      });
    }
    return dateList;
  }

  @override
  Widget build(BuildContext context) {
    List<Map<String, String>> dateList = getDateRange(3, 7);

    return Container(
      height: 52,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: dateList.length,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        itemBuilder: (context, index) {
          bool isSelected = selectedIndex == index;
          bool isToday =
              dateList[index]["fullDate"] ==
              DateFormat('yyyy-MM-dd').format(DateTime.now());

          return GestureDetector(
            onTap: () {
              setState(() {
                selectedIndex = index;
              });
              // Pass the exact same format React uses: "2024-03-10"
              widget.onDateSelected(dateList[index]["fullDate"]!);
            },
            child: Container(
              width: 52,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(4)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    dateList[index]["day"]!, // "Mon", "Tue" - matches React
                    style: TextStyle(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurface,
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w800
                          : FontWeight.w400,
                    ),
                  ),
                  Text(
                    isToday
                        ? "Today"
                        : dateList[index]["date"]!, // "Mar 3" or "Today"
                    style: TextStyle(
                      color: isSelected
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurface,
                      fontSize: 10,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

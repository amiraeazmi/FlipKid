class ImageService {
  static Future<String> fetchImageUrl(String keyword) async {
    // Place Kitten – always returns a cute cat image, 100% reliable
    // Use size 300x200 to fit your flashcard layout
    return "https://placekitten.com/300/200";
  }
}
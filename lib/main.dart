import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyComicApp());
}

class MyComicApp extends StatelessWidget {
  const MyComicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tủ Truyện Cá Nhân',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1E1E1E),
          elevation: 0,
        ),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFBB86FC),
          secondary: Color(0xFF03DAC6),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}

// ==========================================
// 1. MODEL LƯU DỮ LIỆU TRUYỆN
// ==========================================
class Comic {
  final String id;
  final String title;
  final List<String> imagePaths;
  final DateTime createdAt;

  Comic({
    required this.id,
    required this.title,
    required this.imagePaths,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'imagePaths': imagePaths,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Comic.fromJson(Map<String, dynamic> json) => Comic(
        id: json['id'],
        title: json['title'],
        imagePaths: List<String>.from(json['imagePaths']),
        createdAt: DateTime.parse(json['createdAt']),
      );
}

// Model tạm giữ đường dẫn và tên gốc lúc chọn ảnh
class SelectedImage {
  final String path;
  final String name;

  SelectedImage({required this.path, required this.name});
}

// ==========================================
// 2. MÀN HÌNH TRANG CHỦ (DANH SÁCH TRUYỆN)
// ==========================================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Comic> _comics = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadComics();
  }

  Future<void> _loadComics() async {
    final prefs = await SharedPreferences.getInstance();
    final String? rawData = prefs.getString('saved_comics');
    if (rawData != null) {
      final List<dynamic> decoded = jsonDecode(rawData);
      _comics = decoded.map((e) => Comic.fromJson(e)).toList();
      _comics.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    setState(() => _isLoading = false);
  }

  Future<void> _saveComics() async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(_comics.map((e) => e.toJson()).toList());
    await prefs.setString('saved_comics', encoded);
  }

  Future<void> _deleteComic(Comic comic) async {
    for (final imgPath in comic.imagePaths) {
      final file = File(imgPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    setState(() {
      _comics.removeWhere((c) => c.id == comic.id);
    });
    await _saveComics();
  }

  void _confirmDelete(Comic comic) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa truyện?'),
        content: Text('Bạn có chắc muốn xóa "${comic.title}" và toàn bộ ảnh đã lưu không?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _deleteComic(comic);
            },
            child: const Text('Xóa', style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Tủ Truyện (${_comics.length})'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _comics.isEmpty
              ? const Center(
                  child: Text(
                    'Chưa có truyện nào.\nBấm nút + bên dưới để thêm truyện mới.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.72,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: _comics.length,
                  itemBuilder: (context, index) {
                    final comic = _comics[index];
                    final coverPath = comic.imagePaths.isNotEmpty ? comic.imagePaths.first : null;
                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ReaderScreen(comic: comic)),
                        );
                      },
                      onLongPress: () => _confirmDelete(comic),
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        color: const Color(0xFF1E1E1E),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: coverPath != null && File(coverPath).existsSync()
                                  ? Image.file(File(coverPath), fit: BoxFit.cover)
                                  : const Center(child: Icon(Icons.broken_image, size: 48)),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    comic.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${comic.imagePaths.length} trang',
                                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final Comic? newComic = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const UploadComicScreen()),
          );
          if (newComic != null) {
            setState(() => _comics.insert(0, newComic));
            await _saveComics();
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('Đăng truyện'),
      ),
    );
  }
}

// ==========================================
// 3. MÀN HÌNH ĐĂNG TRUYỆN (CHỌN TỪ TỆP + HIỆN TÊN GỐC)
// ==========================================
class UploadComicScreen extends StatefulWidget {
  const UploadComicScreen({super.key});

  @override
  State<UploadComicScreen> createState() => _UploadComicScreenState();
}

class _UploadComicScreenState extends State<UploadComicScreen> {
  final TextEditingController _titleController = TextEditingController();
  final List<SelectedImage> _selectedImages = [];
  bool _isSaving = false;
  int _savedCount = 0;

  // Mở trình quản lý tệp gốc của máy để thấy rõ tên file (1), (2), (3)...
  Future<void> _pickImagesFromFiles() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.any, // Buộc Android mở Trình quản lý Tệp thay vì Thư viện ảnh
      allowMultiple: true,
    );

    if (result != null && result.files.isNotEmpty) {
      setState(() {
        for (final file in result.files) {
          final ext = (file.extension ?? '').toLowerCase();
          const allowed = ['jpg', 'jpeg', 'png', 'webp'];
          if (file.path != null && allowed.contains(ext)) {
            _selectedImages.add(
              SelectedImage(
                path: file.path!,
                name: file.name, // Giữ đúng tên file gốc trong máy
              ),
            );
          }
        }
      });
    }
  }

  // Sắp xếp tự động theo tên file (A -> Z)
  void _sortByName() {
    setState(() {
      _selectedImages.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    });
  }

  Future<void> _saveComic() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập tên truyện!')),
      );
      return;
    }
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn ít nhất 1 ảnh!')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _savedCount = 0;
    });

    final appDir = await getApplicationDocumentsDirectory();
    final comicId = DateTime.now().millisecondsSinceEpoch.toString();
    final comicFolder = Directory(p.join(appDir.path, 'comics', comicId));
    await comicFolder.create(recursive: true);

    final List<String> savedPaths = [];

    for (int i = 0; i < _selectedImages.length; i++) {
      final originalPath = _selectedImages[i].path;
      final targetPath = p.join(comicFolder.path, 'page_${i.toString().padLeft(4, '0')}.jpg');

      final XFile? compressedFile = await FlutterImageCompress.compressAndGetFile(
        originalPath,
        targetPath,
        quality: 82,
        format: CompressFormat.jpeg,
      );

      if (compressedFile != null) {
        savedPaths.add(compressedFile.path);
      } else {
        await File(originalPath).copy(targetPath);
        savedPaths.add(targetPath);
      }

      setState(() => _savedCount = i + 1);
    }

    final newComic = Comic(
      id: comicId,
      title: title,
      imagePaths: savedPaths,
      createdAt: DateTime.now(),
    );

    if (mounted) {
      Navigator.pop(context, newComic);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Đăng Truyện Mới'),
        actions: [
          if (!_isSaving)
            TextButton(
              onPressed: _saveComic,
              child: const Text('LƯU', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
        ],
      ),
      body: _isSaving
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text('Đang nén & lưu ảnh: $_savedCount / ${_selectedImages.length}...'),
                ],
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      TextField(
                        controller: _titleController,
                        decoration: const InputDecoration(
                          labelText: 'Tên truyện',
                          border: OutlineInputBorder(),
                          hintText: 'Nhập tên truyện của bạn...',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _pickImagesFromFiles,
                              icon: const Icon(Icons.folder_open),
                              label: Text('Chọn từ tệp (${_selectedImages.length})'),
                            ),
                          ),
                          if (_selectedImages.length > 1) ...[
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: _sortByName,
                              icon: const Icon(Icons.sort_by_alpha, size: 18),
                              label: const Text('Xếp A-Z'),
                            ),
                          ],
                        ],
                      ),
                      if (_selectedImages.isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Mẹo: Giữ và kéo các mục bên dưới để đổi thứ tự trang.',
                            style: TextStyle(color: Colors.grey, fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    itemCount: _selectedImages.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex -= 1;
                        final item = _selectedImages.removeAt(oldIndex);
                        _selectedImages.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (context, index) {
                      final img = _selectedImages[index];
                      return ListTile(
                        key: ValueKey('${img.path}_$index'),
                        leading: Image.file(
                          File(img.path),
                          width: 48,
                          height: 64,
                          fit: BoxFit.cover,
                        ),
                        // Hiển thị trực tiếp tên file gốc to rõ
                        title: Text(
                          img.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
                        ),
                        subtitle: Text(
                          'Thứ tự: Trang ${index + 1}',
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, color: Colors.redAccent),
                          onPressed: () {
                            setState(() => _selectedImages.removeAt(index));
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

// ==========================================
// 4. MÀN HÌNH ĐỌC TRUYỆN (CUỘN DỌC CÓ KHOẢNG ĐEN PHÂN TRANG)
// ==========================================
class ReaderScreen extends StatefulWidget {
  final Comic comic;
  const ReaderScreen({super.key, required this.comic});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  bool _showUI = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          GestureDetector(
            onTap: () => setState(() => _showUI = !_showUI),
            child: ListView.separated(
              padding: const EdgeInsets.only(top: 0, bottom: 24),
              itemCount: widget.comic.imagePaths.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final file = File(widget.comic.imagePaths[index]);
                if (!file.existsSync()) {
                  return const SizedBox(
                    height: 200,
                    child: Center(child: Text('Không tìm thấy ảnh')),
                  );
                }
                return Image.file(
                  file,
                  fit: BoxFit.fitWidth,
                  width: double.infinity,
                  cacheWidth: 1080,
                );
              },
            ),
          ),
          if (_showUI)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: AppBar(
                title: Text(widget.comic.title),
                backgroundColor: Colors.black.withOpacity(0.75),
              ),
            ),
        ],
      ),
    );
  }
}

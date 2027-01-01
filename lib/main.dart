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

// Model tạm giữ đường dẫn, tên hiển thị và đánh dấu ảnh đã lưu sẵn hay mới chọn
class SelectedImage {
  final String path;
  final String name;
  final bool isExisting;

  SelectedImage({
    required this.path,
    required this.name,
    this.isExisting = false,
  });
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

  Future<void> _updateComicInList(Comic updated) async {
    final idx = _comics.indexWhere((c) => c.id == updated.id);
    if (idx != -1) {
      setState(() => _comics[idx] = updated);
      await _saveComics();
    }
  }

  Future<void> _deleteComic(Comic comic) async {
    for (final imgPath in comic.imagePaths) {
      final file = File(imgPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
    final appDir = await getApplicationDocumentsDirectory();
    final comicFolder = Directory(p.join(appDir.path, 'comics', comic.id));
    if (await comicFolder.exists()) {
      await comicFolder.delete(recursive: true);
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

  // Menu nhấn giữ: Chỉnh sửa hoặc Xóa truyện
  void _showComicOptions(Comic comic) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                comic.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.edit, color: Color(0xFFBB86FC)),
              title: const Text('Chỉnh sửa truyện (tên / thêm / xóa ảnh)'),
              onTap: () async {
                Navigator.pop(ctx);
                final Comic? updated = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => UploadComicScreen(existingComic: comic),
                  ),
                );
                if (updated != null) {
                  await _updateComicInList(updated);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
              title: const Text('Xóa truyện', style: TextStyle(color: Colors.redAccent)),
              onTap: () {
                Navigator.pop(ctx);
                _confirmDelete(comic);
              },
            ),
          ],
        ),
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
                      onTap: () async {
                        final Comic? updatedFromReader = await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ReaderScreen(comic: comic)),
                        );
                        if (updatedFromReader != null) {
                          await _updateComicInList(updatedFromReader);
                        }
                      },
                      onLongPress: () => _showComicOptions(comic),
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
// 3. MÀN HÌNH ĐĂNG & CHỈNH SỬA TRUYỆN
// ==========================================
class UploadComicScreen extends StatefulWidget {
  final Comic? existingComic; // Nếu có dữ liệu -> chế độ Chỉnh sửa
  const UploadComicScreen({super.key, this.existingComic});

  @override
  State<UploadComicScreen> createState() => _UploadComicScreenState();
}

class _UploadComicScreenState extends State<UploadComicScreen> {
  final TextEditingController _titleController = TextEditingController();
  final List<SelectedImage> _selectedImages = [];
  bool _isSaving = false;
  int _savedCount = 0;

  bool get _isEditMode => widget.existingComic != null;

  @override
  void initState() {
    super.initState();
    if (_isEditMode) {
      final comic = widget.existingComic!;
      _titleController.text = comic.title;
      for (final imgPath in comic.imagePaths) {
        _selectedImages.add(
          SelectedImage(
            path: imgPath,
            name: p.basename(imgPath),
            isExisting: true,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  // Mở trình quản lý tệp gốc của máy để thấy rõ tên file (1), (2), (3)...
  Future<void> _pickImagesFromFiles() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.any,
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
                name: file.name,
                isExisting: false,
              ),
            );
          }
        }
      });
    }
  }

  // Hàm so sánh tự nhiên (Natural Sort): hiểu đúng 1, 2, ..., 9, 10, ..., 100
  int _naturalCompare(String a, String b) {
    final regex = RegExp(r'(\d+)|(\D+)');
    final matchesA = regex.allMatches(a.toLowerCase()).toList();
    final matchesB = regex.allMatches(b.toLowerCase()).toList();

    final minLen = matchesA.length < matchesB.length ? matchesA.length : matchesB.length;
    for (int i = 0; i < minLen; i++) {
      final partA = matchesA[i].group(0)!;
      final partB = matchesB[i].group(0)!;

      final numA = int.tryParse(partA);
      final numB = int.tryParse(partB);

      int cmp;
      if (numA != null && numB != null) {
        cmp = numA.compareTo(numB); // So sánh theo giá trị số (2 < 10)
      } else {
        cmp = partA.compareTo(partB); // So sánh theo chữ cái bình thường
      }

      if (cmp != 0) return cmp;
    }
    return matchesA.length.compareTo(matchesB.length);
  }

  // Sắp xếp tự động theo tên file + số thứ tự tự nhiên (1 -> 2 -> ... -> 10 -> 100)
  void _sortByName() {
    setState(() {
      _selectedImages.sort((a, b) => _naturalCompare(a.name, b.name));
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
        const SnackBar(content: Text('Truyện cần ít nhất 1 ảnh!')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
      _savedCount = 0;
    });

    final appDir = await getApplicationDocumentsDirectory();
    final comicId = _isEditMode
        ? widget.existingComic!.id
        : DateTime.now().millisecondsSinceEpoch.toString();
    final comicFolder = Directory(p.join(appDir.path, 'comics', comicId));
    await comicFolder.create(recursive: true);

    final stamp = DateTime.now().millisecondsSinceEpoch;
    final List<String> savedPaths = [];
    final Set<String> keptExistingPaths = {};

    for (int i = 0; i < _selectedImages.length; i++) {
      final img = _selectedImages[i];
      if (img.isExisting && File(img.path).existsSync()) {
        // Ảnh cũ đã nén và lưu sẵn -> giữ nguyên đường dẫn, không nén lại
        savedPaths.add(img.path);
        keptExistingPaths.add(img.path);
      } else {
        // Ảnh mới chọn -> nén JPEG chất lượng 82% và lưu với tên duy nhất tránh ghi đè
        final targetPath = p.join(
          comicFolder.path,
          'page_${stamp}_${i.toString().padLeft(4, '0')}.jpg',
        );

        final XFile? compressedFile = await FlutterImageCompress.compressAndGetFile(
          img.path,
          targetPath,
          quality: 82,
          format: CompressFormat.jpeg,
        );

        if (compressedFile != null) {
          savedPaths.add(compressedFile.path);
        } else {
          await File(img.path).copy(targetPath);
          savedPaths.add(targetPath);
        }
      }

      setState(() => _savedCount = i + 1);
    }

    // Dọn các file ảnh cũ đã bị người dùng bấm X xóa bỏ
    if (_isEditMode) {
      for (final oldPath in widget.existingComic!.imagePaths) {
        if (!keptExistingPaths.contains(oldPath)) {
          final oldFile = File(oldPath);
          if (await oldFile.exists()) {
            await oldFile.delete();
          }
        }
      }
    }

    final resultComic = Comic(
      id: comicId,
      title: title,
      imagePaths: savedPaths,
      createdAt: _isEditMode ? widget.existingComic!.createdAt : DateTime.now(),
    );

    if (mounted) {
      Navigator.pop(context, resultComic);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? 'Chỉnh Sửa Truyện' : 'Đăng Truyện Mới'),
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
                  Text('Đang xử lý & lưu ảnh: $_savedCount / ${_selectedImages.length}...'),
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
                              label: Text(_isEditMode
                                  ? 'Thêm ảnh (${_selectedImages.length})'
                                  : 'Chọn từ tệp (${_selectedImages.length})'),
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
                            'Mẹo: Giữ và kéo các mục bên dưới để đổi thứ tự trang. Bấm X để xóa bớt.',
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
                        leading: File(img.path).existsSync()
                            ? Image.file(
                                File(img.path),
                                width: 48,
                                height: 64,
                                fit: BoxFit.cover,
                              )
                            : const SizedBox(
                                width: 48,
                                height: 64,
                                child: Icon(Icons.broken_image),
                              ),
                        title: Text(
                          img.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
                        ),
                        subtitle: Text(
                          img.isExisting
                              ? 'Trang ${index + 1} • Đã lưu'
                              : 'Trang ${index + 1} • Ảnh mới',
                          style: TextStyle(
                            color: img.isExisting ? Colors.grey : const Color(0xFF03DAC6),
                            fontSize: 12,
                          ),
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
// 4. MÀN HÌNH ĐỌC TRUYỆN (CUỘN DỌC CÓ KHOẢNG ĐEN + NÚT EDIT)
// ==========================================
class ReaderScreen extends StatefulWidget {
  final Comic comic;
  const ReaderScreen({super.key, required this.comic});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late Comic _currentComic;
  bool _showUI = true;
  bool _wasEdited = false;

  @override
  void initState() {
    super.initState();
    _currentComic = widget.comic;
  }

  Future<void> _openEdit() async {
    final Comic? updated = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UploadComicScreen(existingComic: _currentComic),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _currentComic = updated;
        _wasEdited = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.pop(context, _wasEdited ? _currentComic : null);
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            GestureDetector(
              onTap: () => setState(() => _showUI = !_showUI),
              child: ListView.separated(
                padding: const EdgeInsets.only(top: 0, bottom: 24),
                itemCount: _currentComic.imagePaths.length,
                separatorBuilder: (context, index) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final file = File(_currentComic.imagePaths[index]);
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
                  title: Text(_currentComic.title),
                  backgroundColor: Colors.black.withOpacity(0.75),
                  actions: [
                    IconButton(
                      tooltip: 'Chỉnh sửa truyện',
                      icon: const Icon(Icons.edit),
                      onPressed: _openEdit,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

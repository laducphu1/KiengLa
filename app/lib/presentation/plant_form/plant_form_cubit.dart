import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/photos/photo_processing.dart';
import '../../domain/logic/dates.dart';
import '../../domain/logic/ids.dart';
import '../../domain/logic/plant_code.dart';
import '../../domain/logic/text.dart';
import '../../domain/models/plant.dart';
import '../../domain/repositories/repositories.dart';

class PlantFormState extends Equatable {
  const PlantFormState({
    required this.purchaseDate,
    this.newPhoto,
    this.existingPhotoPath,
    this.cultivarName = '',
    this.seller = '',
    this.priceText = '',
    this.scientificName = '',
    this.notes = '',
    this.processingPhoto = false,
    this.saving = false,
    this.error,
    this.savedCode,
  });

  /// Ảnh vừa chọn, đã nén; null nếu chưa chọn ảnh mới.
  final ProcessedPhoto? newPhoto;

  /// Ảnh hiện có khi sửa cây.
  final String? existingPhotoPath;

  final String cultivarName;
  final DateTime purchaseDate;
  final String seller;
  final String priceText;
  final String scientificName;
  final String notes;
  final bool processingPhoto;
  final bool saving;
  final String? error;

  /// Có giá trị khi đã lưu xong; trang đóng lại và báo mã cây.
  final String? savedCode;

  bool get hasPhoto => newPhoto != null || existingPhotoPath != null;

  /// Ba trường bắt buộc (FR1.1): ảnh, tên dòng, ngày mua (luôn có).
  bool get canSave =>
      hasPhoto && cultivarName.trim().isNotEmpty && !processingPhoto && !saving;

  PlantFormState copyWith({
    ProcessedPhoto? newPhoto,
    String? cultivarName,
    DateTime? purchaseDate,
    String? seller,
    String? priceText,
    String? scientificName,
    String? notes,
    bool? processingPhoto,
    bool? saving,
    String? Function()? error,
    String? savedCode,
  }) =>
      PlantFormState(
        newPhoto: newPhoto ?? this.newPhoto,
        existingPhotoPath: existingPhotoPath,
        cultivarName: cultivarName ?? this.cultivarName,
        purchaseDate: purchaseDate ?? this.purchaseDate,
        seller: seller ?? this.seller,
        priceText: priceText ?? this.priceText,
        scientificName: scientificName ?? this.scientificName,
        notes: notes ?? this.notes,
        processingPhoto: processingPhoto ?? this.processingPhoto,
        saving: saving ?? this.saving,
        error: error == null ? this.error : error(),
        savedCode: savedCode ?? this.savedCode,
      );

  @override
  List<Object?> get props => [
        newPhoto?.thumb.length,
        existingPhotoPath,
        cultivarName,
        purchaseDate,
        seller,
        priceText,
        scientificName,
        notes,
        processingPhoto,
        saving,
        error,
        savedCode,
      ];
}

/// Thêm cây mới, hoặc sửa [existing].
class PlantFormCubit extends Cubit<PlantFormState> {
  PlantFormCubit({
    required Repositories repositories,
    required PhotoProcessor processor,
    this.existing,
    DateTime Function()? clock,
  })  : _repos = repositories,
        _processor = processor,
        _clock = clock ?? DateTime.now,
        super(existing == null
            ? PlantFormState(purchaseDate: dateOnly((clock ?? DateTime.now)()))
            : PlantFormState(
                purchaseDate: existing.purchaseDate,
                existingPhotoPath: existing.photoPath,
                cultivarName: existing.cultivarName,
                seller: existing.seller ?? '',
                priceText: existing.priceVnd?.toString() ?? '',
                scientificName: existing.scientificName ?? '',
                notes: existing.notes ?? '',
              ));

  final Repositories _repos;
  final PhotoProcessor _processor;
  final DateTime Function() _clock;
  final Plant? existing;

  bool get isEditing => existing != null;

  Future<void> photoPicked(Uint8List raw) async {
    emit(state.copyWith(processingPhoto: true, error: () => null));
    try {
      final photo = await _processor.process(raw);
      emit(state.copyWith(newPhoto: photo, processingPhoto: false));
    } on PhotoProcessingException catch (e) {
      emit(state.copyWith(processingPhoto: false, error: () => e.message));
    }
  }

  void cultivarNameChanged(String v) => emit(state.copyWith(cultivarName: v));
  void sellerChanged(String v) => emit(state.copyWith(seller: v));
  void priceChanged(String v) => emit(state.copyWith(priceText: v));
  void scientificNameChanged(String v) => emit(state.copyWith(scientificName: v));
  void notesChanged(String v) => emit(state.copyWith(notes: v));

  /// Ngày mua không được sau hôm nay.
  void purchaseDateChanged(DateTime d) {
    final today = dateOnly(_clock());
    final picked = dateOnly(d);
    emit(state.copyWith(purchaseDate: picked.isAfter(today) ? today : picked));
  }

  Future<void> save() async {
    if (!state.canSave) return;
    emit(state.copyWith(saving: true, error: () => null));
    try {
      final id = existing?.id ?? newId();
      final code = existing?.code ??
          nextPlantCode((await _repos.plants.watchAll().first).map((p) => p.code));

      var photoPath = state.existingPhotoPath;
      final photo = state.newPhoto;
      if (photo != null) {
        photoPath = await _repos.photos.savePlantPhoto(
          id,
          main: photo.main,
          thumb: photo.thumb,
          replacing: existing?.photoPath,
        );
      }

      String? optional(String v) => v.trim().isEmpty ? null : v.trim();
      final plant = Plant(
        id: id,
        code: code,
        cultivarName: state.cultivarName.trim(),
        purchaseDate: state.purchaseDate,
        photoPath: photoPath,
        status: existing?.status ?? PlantStatus.alive,
        placement: existing?.placement ?? const Unplaced(),
        seller: optional(state.seller),
        priceVnd: parseVnd(state.priceText),
        scientificName: optional(state.scientificName),
        notes: optional(state.notes),
      );
      await _repos.plants.save(plant);
      emit(state.copyWith(saving: false, savedCode: code));
    } catch (e) {
      emit(state.copyWith(saving: false, error: () => 'Không lưu được: $e'));
    }
  }
}

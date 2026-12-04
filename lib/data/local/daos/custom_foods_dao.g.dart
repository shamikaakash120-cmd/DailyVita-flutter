// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'custom_foods_dao.dart';

// ignore_for_file: type=lint
mixin _$CustomFoodsDaoMixin on DatabaseAccessor<AppDatabase> {
  $CustomFoodsTable get customFoods => attachedDatabase.customFoods;
  CustomFoodsDaoManager get managers => CustomFoodsDaoManager(this);
}

class CustomFoodsDaoManager {
  final _$CustomFoodsDaoMixin _db;
  CustomFoodsDaoManager(this._db);
  $$CustomFoodsTableTableManager get customFoods =>
      $$CustomFoodsTableTableManager(_db.attachedDatabase, _db.customFoods);
}

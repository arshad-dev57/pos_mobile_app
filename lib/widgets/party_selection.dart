import 'package:flutter/material.dart';
import '../services/pos_api_service.dart';
import '../services/pos_data_service.dart';

mixin PartySelection<T extends StatefulWidget> on State<T> {
  final pickedParties=<String,String>{};
  String? _company;
  bool _deleting=false;
  void toggleParty(String id,String name) {
    if (_deleting) return;
    final company=PosApiService.instance.activeCompanyId;
    setState((){
      if(company!=_company) pickedParties.clear();
      _company=company;
      if(pickedParties.remove(id)==null) pickedParties[id]=name;
    });
  }

  AppBar selectionBar({required bool supplier,required Future<void> Function() reload}) => AppBar(
    leading:IconButton(icon:const Icon(Icons.close),onPressed:_deleting?null:()=>setState(pickedParties.clear)),
    title:Text('${pickedParties.length} selected'),
    actions:[IconButton(tooltip:'Delete selected',icon:const Icon(Icons.delete_outline),
      onPressed:_deleting?null:() async {
        final selected=Map.of(pickedParties), company=_company!;
        setState(()=>_deleting=true);
        try {
          final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
            title:Text('Delete ${selected.length} ${supplier?'supplier(s)':'customer(s)'}?'),
            content:Text('Remove from this company: ${selected.values.take(4).join(', ')}${selected.length>4?'…':''}? This changes the server records.'),
            actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
              FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))],
          ));
          if(!mounted || ok!=true) return;
          final failures=<String>[];
          for(final entry in selected.entries) {
            if(!mounted || PosApiService.instance.activeCompanyId!=company) break;
            try {
              await PosDataService.instance.deleteParty(company,entry.key,supplier:supplier);
              pickedParties.remove(entry.key);
            } catch(e) {failures.add('${entry.value}: $e');}
          }
          if(!mounted || PosApiService.instance.activeCompanyId!=company) return;
          await reload();
          if(mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(
              '${selected.length-pickedParties.length} deleted.${failures.isEmpty?'':' ${failures.first}'}')));
          }
        } finally {if(mounted) setState(()=>_deleting=false);}
      })],
  );
}

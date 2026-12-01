extends RefCounted
## AI native bridge: edge ONNX ranks legal candidates; rules remain authoritative.
## The bridge never mutates sim.state and never expands the candidate set.
const IC=preload("res://inference_client.gd")
const MODEL=preload("res://bailian_adapter.gd")
var client=null
var model_id:=IC.SUPPORTED_MODEL
var last_audit:Dictionary={}

func setup(python_path:String, sidecar_path:String, model_path:String, tokenizer_dir:String) -> bool:
 client=IC.new()
 client.configure_onnx(python_path,sidecar_path,model_path,tokenizer_dir)
 client.set_transport("local-onnx")
 return str(client.status())=="local-onnx"

func native_ready()->bool:
 return client!=null and str(client.status())=="local-onnx"

func _legal_candidates(candidates:Array)->Array:
 var out:Array=[]
 for candidate in candidates:
  if bool(candidate.get("legal",false)):
   out.append(candidate.duplicate(true))
 return out

func _rule_fallback(candidates:Array, seed:int, person_id:String, reason:String)->Dictionary:
 var legal:=_legal_candidates(candidates)
 if legal.is_empty():
  last_audit=MODEL.audit_record(seed,person_id,candidates,{},reason)
  return {"ok":false,"action_id":"","source":"rule_fallback","reason":"no_legal_candidate","audit":last_audit}
 legal.sort_custom(func(a,b):
  var av:=float(a.get("score",0.0));var bv:=float(b.get("score",0.0))
  if is_equal_approx(av,bv):return str(a.get("id",""))<str(b.get("id",""))
  return av>bv)
 var chosen:=str(legal[0].get("id",""))
 var output:Dictionary={"action_id":chosen,"rationale_tags":["规则回退"]}
 last_audit=MODEL.audit_record(seed,person_id,candidates,output,reason)
 return {"ok":true,"action_id":chosen,"source":"rule_fallback","rationale_tags":["规则回退"],"audit":last_audit}

func choose(candidates:Array, observable_state:Dictionary, seed:int, person_id:String="")->Dictionary:
 var legal:=_legal_candidates(candidates)
 if legal.is_empty():
  return _rule_fallback(candidates,seed,person_id,"no_legal_candidate")
 if not native_ready():
  return _rule_fallback(candidates,seed,person_id,"model_unavailable_or_disabled")
 var options:Array=[]
 for candidate in legal:
  options.append(str(candidate.get("id","")))
 var result:Dictionary=client.score_candidates(options,"在不改变世界状态的前提下，为居民对合法行动候选排序。",observable_state,0)
 if not bool(result.get("ok",false)):
  return _rule_fallback(candidates,seed,person_id,"native_inference_failed:"+str(result.get("reason","unknown")))
 var index:=int(result.get("index",-1))
 if index<0 or index>=legal.size():
  return _rule_fallback(candidates,seed,person_id,"native_index_out_of_range")
 var chosen:=str(legal[index].get("id",""))
 var output:Dictionary={"action_id":chosen,"rationale_tags":[]}
 last_audit=MODEL.audit_record(seed,person_id,candidates,output)
 last_audit["enabled"]=true
 last_audit["fallback_reason"]="native_ranker_selected"
 last_audit["model_id"]=model_id
 last_audit["logits"]=result.get("logits",[])
 last_audit["n_tokens"]=int(result.get("n_tokens",0))
 return {"ok":true,"action_id":chosen,"source":"edge_onnx","rationale_tags":[],"logits":result.get("logits",[]),"audit":last_audit}

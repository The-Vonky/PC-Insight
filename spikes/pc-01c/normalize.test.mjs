import { normalizeInventory } from "./normalize.mjs";
// Synthetic cases; not hardware measurements.
function runTests(normalize) {
  const f = (key,value) => ({kind:"field",key,value});
  const p = (...nodes) => ({title:"Processors",nodes});
  const g = (...nodes) => ({title:"Graphics",nodes});
  const lookup = (r,k) => r.observations.find(o=>o.metric===k);
  const check = (name,fn) => { if (!fn()) throw new Error("FAIL: "+name); return name; };
  const cases=[];
  cases.push(check("valid counts",()=>{const r=normalize([p(f("Number of threads","16"),f("Number of sockets","1")),g(f("Number of adapters","2"))]);return r.observations.map(o=>o.value).join(",")==="16,1,2" && r.observations.every(o=>o.status==="reported")}));
  cases.push(check("missing does not imply zero",()=>normalize([]).observations.every(o=>o.status==="unavailable"&&!Object.hasOwn(o,"value"))));
  cases.push(check("zero GPU preserved",()=>lookup(normalize([g(f("Number of adapters","0"))]),"gpu.adapter_count").value===0));
  cases.push(check("zero CPU rejected",()=>lookup(normalize([p(f("Number of threads","0"))]),"cpu.logical_threads").status==="invalid"));
  cases.push(check("duplicates rejected",()=>lookup(normalize([p(f("Number of threads","8"),f("Number of threads","16"))]),"cpu.logical_threads").reason==="duplicate_field"));
  cases.push(check("duplicate sections rejected",()=>lookup(normalize([p(),p()]),"cpu.sockets").reason==="duplicate_section"));
  cases.push(check("invalid numeric forms",()=>["1e3","-1","1.5","NaN"," 8","0008",8,null,"9999999"].every(v=>lookup(normalize([p(f("Number of threads",v))]),"cpu.logical_threads").status==="invalid")));
  cases.push(check("malformed nodes",()=>lookup(normalize([{title:"Processors",nodes:null}]),"cpu.logical_threads").status==="invalid"));
  cases.push(check("private fields and dumps excluded",()=>{const r=JSON.stringify(normalize([p(f("Number of threads","8"),f("Serial number","SECRET123"),{kind:"hex",title:"SECRET456",bytes:[1,2]}),{title:"Network",nodes:[f("MAC address","SECRET789")]}]));return !r.includes("SECRET")}));
  cases.push(check("nested fields not mistaken for machine counts",()=>lookup(normalize([p({kind:"group",title:"Socket",value:"",children:[f("Number of threads","8")]})]),"cpu.logical_threads").status==="unavailable"));
  cases.push(check("invalid root rejected",()=>{try{normalize({});return false}catch{return true}}));
  cases.push(check("unverified provenance retained",()=>normalize([]).verification==="unverified_input"));
  return cases;
}
const passed = runTests(normalizeInventory);
console.log(`${passed.length} cases passed`);

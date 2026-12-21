import {ref,watch,onBeforeUnmount,type Ref} from 'vue'
import {adminContentSession} from './admin-content-session'
import {ApiUploadMediaRepository,type UploadMediaRepository} from '../data/upload-media-repository'
export function useContentImages(urls:Readonly<Ref<string[]>>,repository:UploadMediaRepository=new ApiUploadMediaRepository()){
  const sources=ref<(string|undefined)[]>([]),session=adminContentSession();let epoch=0;const blobs=new Set<string>()
  function clear(){epoch++;for(const url of blobs)URL.revokeObjectURL(url);blobs.clear();sources.value=[]}
  watch([urls,session],async([values,key])=>{clear();if(!key)return;const n=epoch;sources.value=values.map(()=>undefined);await Promise.all(values.map(async(value,i)=>{try{const image=await repository.read(value);if(n!==epoch){if(image.temporary)URL.revokeObjectURL(image.url);return;}if(image.temporary)blobs.add(image.url);sources.value[i]=image.url;}catch{/* Permission and missing files remain unavailable. */}}))},{immediate:true})
  onBeforeUnmount(clear);return sources
}

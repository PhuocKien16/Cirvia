import {httpClient} from '@/core/http/client'
import {env} from '@/core/config/env'
import {safeMediaUrl} from '@/shared/utils/content-format'
import {requireContentSuccess} from './content-api'
export interface UploadMediaRepository { read(url: string): Promise<{url:string;temporary:boolean}> }
export class ApiUploadMediaRepository implements UploadMediaRepository {
  async read(value:string) {
    const safe=safeMediaUrl(value);if(!safe)throw new Error('Invalid image URL')
    const uri=new URL(safe),base=new URL(env.apiBaseUrl,window.location.origin)
    // Never send the backend credential to external image hosts.
    if(uri.origin!==base.origin || !/^\/uploads\/[0-9]+-[a-fA-F0-9-]{36}\.(jpg|jpeg|png|webp)$/.test(uri.pathname))return {url:safe,temporary:false}
    if(uri.search||uri.hash)throw new Error('Invalid image path')
    const r=await httpClient.get<Blob>(uri.href,{responseType:'blob',validateStatus:()=>true});requireContentSuccess(r)
    if(r.data.size>10*1024*1024||!r.data.type.startsWith('image/'))throw new Error('Invalid image response')
    return {url:URL.createObjectURL(r.data),temporary:true}
  }
}

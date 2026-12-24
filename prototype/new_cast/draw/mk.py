import json,sys
def shape(name,views=('front','right','back'),seed=56,up=1024,remesh=512,faces=200000,tex=2048):
    n={}
    def a(i,t,**k): n[str(i)]={'class_type':t,'inputs':k}
    def r(i,s=0): return [str(i),s]
    a(319,'UNETLoader',unet_name='pixal3d_multiview_int8_convrot.safetensors',weight_dtype='default')
    a(15,'CLIPVisionLoader',clip_name='dino_v3_L_naf_fp32.safetensors')
    a(117,'VAELoader',vae_name='trellis_2_shape_vae_bf16.safetensors'); a(118,'VAELoader',vae_name='trellis_2_texture_vae_bf16.safetensors')
    v={}
    for i,s in enumerate(views): a(400+i,'LoadImage',image=f'dh_{name}_{s}.png'); v[s]=r(400+i)
    a(324,'Pixal3DMultiViewConditioning',clip_vision_model=r(15),fov=20,**v)
    a(87,'EmptyTrellis2LatentStructure',batch_size=1)
    a(199,'CFGOverride',model=r(319),cfg=1,start_percent=.667,end_percent=1); a(125,'RescaleCFG',model=r(199),multiplier=.7); a(108,'ModelSamplingSD3',model=r(125),shift=5)
    a(279,'CFGOverride',model=r(319),cfg=1,start_percent=.769,end_percent=1); a(126,'RescaleCFG',model=r(279),multiplier=.5)
    ks=lambda i,m,p,l,seed,st,cfg,sch='normal':a(i,'KSampler',model=r(m),positive=r(p),negative=r(p,1),latent_image=l,seed=seed,steps=st,cfg=cfg,sampler_name='euler',scheduler=sch,denoise=1)
    ks(3,108,324,r(87),seed,12,7.5); a(119,'VaeDecodeStructureTrellis2',samples=r(3),vae=r(117),resolution='32')
    a(91,'Trellis2ShapeStage',positive=r(324),negative=r(324,1),voxel=r(119)); ks(18,126,91,r(91,2),42,20,7.5)
    a(94,'Trellis2UpsampleStage',positive=r(91),negative=r(91,1),shape_latent=r(18),vae=r(117),target_resolution=up); ks(23,126,94,r(94,2),42,12,7.5,'simple')
    a(98,'Trellis2TextureStage',positive=r(94),negative=r(94,1),shape_latent=r(23)); ks(12,319,98,r(98,2),43,12,1)
    a(92,'VaeDecodeShapeTrellis',samples=r(23),vae=r(117)); a(93,'VaeDecodeTextureTrellis',samples=r(12),vae=r(118),shape_subdivides=r(92,1))
    a(241,'RemeshMesh',mesh=r(92),resolution=remesh,sign_mode='solid',**{'sign_mode.fill':20,'sign_mode.qef':False},band=1,project_back=0,fix_poles=False,smooth_iters=3,drop_small_components=.01,precluster_max_verts=20000000)
    a(186,'DecimateMesh',mesh=r(241),target_face_count=faces,placement_mode='midpoint'); a(238,'MeshSmoothNormals',mesh=r(186),crease_angle=180)
    a(196,'UnwrapMesh',mesh=r(238),segmenter='pec',resolution=tex,padding=2,weld_distance=.0002)
    a(147,'BakeTextureFromVoxel',mesh=r(196),voxel_colors=r(93),reference_mesh=r(92),texture_size=tex)
    a(210,'ApplyTextureToMesh',mesh=r(196),base_color=r(147),metallic=r(147,1),roughness=r(147,2)); a(260,'MeshSmoothNormals',mesh=r(210),crease_angle=180)
    a(372,'SaveGLB',mesh=r(260),filename_prefix=f'3d/dh_{name}')
    return n
def draw(items,size=(832,1216),seed=7,ref=None):
    """items: [(file prefix, prompt)], optional ref = input image names"""
    n={}
    def a(i,t,**k): n[str(i)]={'class_type':t,'inputs':k}
    r=lambda i,s=0:[str(i),s]
    a(1,'UNETLoader',unet_name='flux-2-klein-4b-fp8.safetensors',weight_dtype='default'); a(2,'CLIPLoader',clip_name='qwen_3_4b.safetensors',type='flux2',device='default'); a(3,'VAELoader',vae_name='flux2-vae.safetensors'); a(4,'KSamplerSelect',sampler_name='euler')
    a(5,'Flux2Scheduler',steps=4,width=size[0],height=size[1]); a(6,'EmptyFlux2LatentImage',width=size[0],height=size[1],batch_size=1)
    for j,(f,p) in enumerate(items):
        b=100+j*20; a(b,'CLIPTextEncode',clip=r(2),text=p); a(b+1,'ConditioningZeroOut',conditioning=r(b)); pos,neg=r(b),r(b+1)
        if ref:
            a(b+2,'LoadImage',image=ref[j]); a(b+3,'VAEEncode',pixels=r(b+2),vae=r(3)); a(b+4,'ReferenceLatent',conditioning=pos,latent=r(b+3)); a(b+5,'ReferenceLatent',conditioning=neg,latent=r(b+3)); pos,neg=r(b+4),r(b+5)
        a(b+6,'CFGGuider',model=r(1),positive=pos,negative=neg,cfg=1); a(b+7,'RandomNoise',noise_seed=seed+j); a(b+8,'SamplerCustomAdvanced',noise=r(b+7),guider=r(b+6),sampler=r(4),sigmas=r(5),latent_image=r(6)); a(b+9,'VAEDecode',samples=r(b+8),vae=r(3)); a(b+10,'SaveImage',images=r(b+9),filename_prefix=f)
    return n
if __name__=='__main__': print(json.dumps(shape(sys.argv[1]),ensure_ascii=False))

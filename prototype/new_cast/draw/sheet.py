import cast,json,sys
P=" Full body from head to boots, standing upright, seen exactly from the front, symmetrical A-pose: legs slightly apart, both arms straight and held well away from the body, empty open hands, neutral closed mouth. Only one character, centered, whole figure visible with margin above the head and below the feet. Plain flat light grey background, even soft light, no cast shadow, no text, no props. Fantasy strategy game character concept art, painterly storybook illustration, crisp detail, rich believable materials, realistic body proportions."
O=" Only one creature, centered, wholly visible with margin. Plain flat light grey background, even soft light, no cast shadow, no text. Fantasy strategy game creature concept art, painterly storybook illustration, crisp detail."
def job(ks,seed=8,size=(832,1216)):
    n={}
    def a(i,t,**k): n[i]={'class_type':t,'inputs':k}
    a('1','UNETLoader',unet_name='flux-2-klein-4b-fp8.safetensors',weight_dtype='default'); a('2','CLIPLoader',clip_name='qwen_3_4b.safetensors',type='flux2',device='default'); a('3','VAELoader',vae_name='flux2-vae.safetensors'); a('4','KSamplerSelect',sampler_name='euler'); a('5','Flux2Scheduler',steps=4,width=size[0],height=size[1]); a('6','EmptyFlux2LatentImage',width=size[0],height=size[1],batch_size=1); a('7','RandomNoise',noise_seed=seed)
    a('8','CLIPTextEncode',clip=['2',0],text=''); a('9','ConditioningZeroOut',conditioning=['8',0]); a('10','PrimitiveStringMultiline',value=P)
    for k,d in ks.items():
        a(k+'t','StringConcatenate',string_a=d,string_b=['10',0],delimiter=''); a(k+'c','CLIPTextEncode',clip=['2',0],text=[k+'t',0]); a(k+'g','CFGGuider',model=['1',0],positive=[k+'c',0],negative=['9',0],cfg=1); a(k+'s','SamplerCustomAdvanced',noise=['7',0],guider=[k+'g',0],sampler=['4',0],sigmas=['5',0],latent_image=['6',0]); a(k+'d','VAEDecode',samples=[k+'s',0],vae=['3',0]); a(k,'SaveImage',images=[k+'d',0],filename_prefix='dh_cast/'+k+'_front')
    return n
if __name__=='__main__':
    ks=list(cast.C); part=ks[int(sys.argv[1]):int(sys.argv[2])]; print(json.dumps(job({k:cast.C[k][0+1]+'.' for k in part}),separators=(',',':')))

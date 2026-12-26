@binding(0) @group(0) var tex_0 : texture_2d<f32>;

@binding(1) @group(0) var<storage, read_write> out_0 : array<f32>;

@compute
@workgroup_size(8, 8, 1)
fn main(@builtin(global_invocation_id) tid_0 : vec3<u32>)
{
    var _S1 : u32 = tid_0.x;
    var _S2 : u32 = tid_0.y;
    var _S3 : vec3<i32> = vec3<i32>(i32(_S1), i32(_S2), i32(0));
    var c_0 : vec4<f32> = (textureLoad((tex_0), ((_S3)).xy, ((_S3)).z));
    out_0[_S2 * u32(8) + _S1] = dot(vec3<f32>(0.29899999499320984f, 0.58700001239776611f, 0.11400000005960464f), vec3<f32>(c_0.x, c_0.y, c_0.z));
    return;
}


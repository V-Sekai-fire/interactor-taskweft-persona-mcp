#version 300 es
precision highp float;

#line 2 0
uniform sampler2D tex_0;


#line 5244 1
#line 5244
layout(location = 0)
out vec4 color_1;


#line 5 0
void main()
{

#line 6
    ivec3 _S1 = ivec3(int(uint(gl_FragCoord.x * 8.0)), int(uint(gl_FragCoord.y * 8.0)), 0);

#line 6
    vec4 c_0 = (texelFetch((tex_0), ((_S1)).xy, ((_S1)).z));

#line 6
    color_1 = vec4(dot(vec3(0.29899999499320984, 0.58700001239776611, 0.11400000005960464), vec3(c_0.x, c_0.y, c_0.z)), 0.0, 0.0, 1.0);

    return;
}

